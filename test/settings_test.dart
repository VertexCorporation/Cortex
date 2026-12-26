import 'package:cortex/sheet.dart';
// test/settings_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/settings/providers/general.dart';
import 'package:cortex/settings/services/auth.dart';
import 'package:cortex/settings/services/profile.dart';
import 'package:cortex/settings/sections/user.dart';
import 'package:cortex/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

// --- MOCK LOCALIZATIONS ---

class _MockLocalizations implements AppLocalizations {
  @override
  String get linkSent => 'Link sent';

  @override
  dynamic noSuchMethod(Invocation invocation) => '';
}

// --- FAKES ---

class FakeUser extends Fake implements User {
  @override
  String get uid => 'test_uid';

  @override
  String? get email => 'test@example.com';
}

class FakeAuthService implements AuthService {
  bool verified = true;
  int reloadCalledCount = 0;
  int sendEmailCalledCount = 0;
  final FakeUser _fakeUser = FakeUser();

  @override
  bool isCurrentUserVerified() => verified;

  @override
  Future<void> reloadCurrentUser() async {
    reloadCalledCount++;
  }

  @override
  Future<void> sendVerificationEmail() async {
    sendEmailCalledCount++;
  }

  // CORRECTED OVERRIDE HERE
  @override
  Future<void> changePassword(
      {required String oldPassword, required String newPassword}) async {}

  @override
  User? get currentUser => _fakeUser; // Returns non-null user

  @override
  bool hasPasswordProvider() => password;

  bool password = true;

  @override
  bool get isLoggedIn => true;

  @override
  Future<void> signOutFromProviders() async {}
}

class FakeProfileService implements ProfileService {
  Map<String, dynamic> fakeData = {
    'accountType': 'standard',
    'verifyAttempts': 0,
  };
  int incrementAttemptsCalled = 0;

  @override
  Future<Map<String, dynamic>> fetchUserData() async {
    return fakeData;
  }

  @override
  Future<void> incrementVerificationAttempts() async {
    incrementAttemptsCalled++;
    if (fakeData.containsKey('verifyAttempts')) {
      fakeData['verifyAttempts'] = (fakeData['verifyAttempts'] as int) + 1;
    }
  }

  @override
  Future<void> redeemCreatorCode(String code) async {}

  @override
  Future<void> requestAccountDeletion(String expectedUid) async {}

  @override
  Future<void> updateUsername(String newUsername) async {}
}

class FakeNotificationService implements IntrovertNotificationService {
  String? lastMessage;
  NotificationType? lastType;

  @override
  void showNotification({
    required String message,
    NotificationType type = NotificationType.neutral,
    double bottomOffset = 0.1,
    double fontSize = 0.038,
    bool oneLine = false,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onTap,
    bool isAxonMode = false,
    double axonWidth = 0.0,
    bool isChatMode = false,
  }) {
    lastMessage = message;
    lastType = type;
  }

  @override
  void dismissCurrentNotification() {}

  @override
  GlobalKey<NavigatorState> get navigatorKey => GlobalKey<NavigatorState>();
}

class FakeInternetProvider extends InternetProvider {
  bool _connected = true;

  @override
  bool get isConnected => _connected;

  void setConnected(bool value) {
    _connected = value;
  }
}

class FakeUserProvider extends UserProvider {
  final FakeProfileService profileService;

  FakeUserProvider(this.profileService);

  @override
  Future<void> fetchInitialData(User user) async {
    final data = await profileService.fetchUserData();
    userData = data;
  }
}

void main() {
  testWidgets('Settings exposes account security actions and password requires a password provider',
      (tester) async {
    final auth = FakeAuthService();
    final profile = FakeProfileService();
    final notifications = FakeNotificationService();
    final userProvider = FakeUserProvider(profile);
    final general = SettingsGeneralProvider(
      authService: auth,
      profileService: profile,
      notificationService: notifications,
      userProvider: userProvider,
    );
    final theme = ThemeProvider('dark');
    addTearDown(general.dispose);
    addTearDown(theme.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthService>.value(value: auth),
          ChangeNotifierProvider<SettingsGeneralProvider>.value(
            value: general,
          ),
          ChangeNotifierProvider<ThemeProvider>.value(value: theme),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(child: SecuritySection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Security'), findsOneWidget);
    expect(find.text('Device security'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    expect(find.text('Change password'), findsOneWidget);
    for (final enabled in [true, false]) {
      auth.password = enabled;
      showPreferencePanel<void>(
        tester.element(find.byType(SecuritySection)),
        'Security',
        (_) => const PasswordSection(),
      );
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Change password')), enabled ? findsOneWidget : findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  group('SettingsGeneralProvider Tests', () {
    late SettingsGeneralProvider provider;
    late FakeAuthService auth;
    late FakeProfileService profile;
    late FakeNotificationService notifications;
    late FakeUserProvider userProvider;

    setUp(() {
      auth = FakeAuthService();
      profile = FakeProfileService();
      notifications = FakeNotificationService();
      userProvider = FakeUserProvider(profile);

      provider = SettingsGeneralProvider(
        authService: auth,
        profileService: profile,
        notificationService: notifications,
        userProvider: userProvider,
      );
    });

    test('Initial state getters', () {
      // isLoading becomes false almost immediately because cache check is synchronous
      // and it sets loading to false before fetching fresh data.
      expect(provider.isLoading, false);
      expect(provider.hasInternet, true);
      expect(provider.isResendingEmail, false);
      expect(provider.isVerified, true);
    });

    test('isAnonymous check', () async {
      await provider
          .refreshData(); // This loads data from profile into userProvider
      expect(provider.isAnonymous, false);

      profile.fakeData = {'accountType': 'anonymous'};
      await provider.refreshData();
      expect(provider.isAnonymous, true);
    });

    test('Subscription Entitlement Logic', () async {
      await provider.refreshData();
      // No subscription map -> free.
      expect(provider.subscription.effectiveTier, SubscriptionTier.free);

      profile.fakeData = {
        'subscription': {
          'tier': 'plus',
          'mode': 'renewable',
          'status': 'active',
          'expiresAt':
              Timestamp.fromDate(DateTime.now().add(const Duration(days: 30))),
        },
      };
      await provider.refreshData();
      expect(provider.subscription.effectiveTier, SubscriptionTier.plus);

      profile.fakeData = {
        'subscription': {
          'tier': 'plus',
          'mode': 'renewable',
          'status': 'active',
          'expiresAt': Timestamp.fromDate(
              DateTime.now().subtract(const Duration(days: 1))),
        },
      };
      await provider.refreshData();
      expect(provider.subscription.effectiveTier, SubscriptionTier.free);

      profile.fakeData = {
        'subscription': {
          'tier': 'pro',
          'mode': 'lifetime',
          'status': 'active',
          'source': 'admin',
        },
      };
      await provider.refreshData();
      expect(provider.subscription.effectiveTier, SubscriptionTier.pro);
    });

    test('Resend Verification Email Flow', () async {
      auth.verified = false;
      await provider.resendVerificationEmail(_MockLocalizations());

      expect(provider.isResendingEmail, false);
      expect(auth.sendEmailCalledCount, 1);
      expect(profile.incrementAttemptsCalled, 1);
      expect(notifications.lastType, NotificationType.success);
    });

    test('Resend Verification Limit', () async {
      profile.fakeData = {'verifyAttempts': 2};
      await provider.refreshData();
      await provider.resendVerificationEmail(_MockLocalizations());
      expect(auth.sendEmailCalledCount, 0);
    });
  });
}
