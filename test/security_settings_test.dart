import 'package:cortex/security/screen.dart';
import 'package:cortex/sheet.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/sections/user.dart';
import 'package:cortex/settings/services/recent_auth.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _GuestAuth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => null;

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Preview masking survives reload and a failed native change', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = Preferences.instance..load(store);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <bool>[];
    messenger.setMockMethodCallHandler(Preferences.platform, (call) async {
      expect(call.method, 'maskPreview');
      calls.add(call.arguments as bool);
      if (call.arguments == false) throw PlatformException(code: 'unavailable');
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(Preferences.platform, null),
    );
    await prefs.apply({Pref.privacy: 1});
    await expectLater(
      prefs.apply({Pref.privacy: 0}),
      throwsA(isA<PlatformException>()),
    );
    prefs.load(store);
    expect(Pref.privacy.enabled, isTrue);
    await prefs.syncPreview();
    expect(calls, [true, false, true]);
  });
  Widget app(Widget child) => MaterialApp(
    locale: const Locale('tr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
  for (final mode in ['dark', 'light']) {
    testWidgets(
      'Security opens one shared sheet with one privacy switch at 320px in $mode',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 640);
        addTearDown(t.view.reset);
        AppColors.currentTheme = mode;
        addTearDown(() => AppColors.currentTheme = 'light');
        await t.pumpWidget(app(SecuritySection(auth: _GuestAuth())));
        await t.pumpAndSettle();
        final rows = find.byType(SettingRow);
        expect(rows, findsOneWidget);
        await t.tap(rows);
        await t.pumpAndSettle();
        final panel = find.byType(SecurityPanel);
        expect(panel, findsOneWidget);
        expect(find.ancestor(of: panel, matching: find.byType(BottomSheet)),
            findsOneWidget);
        expect(find.byType(PanelGrip), findsOneWidget);
        final l = AppLocalizations.of(t.element(panel))!;
        expect(find.text(l.prefPrivacy), findsOneWidget);
        expect(find.text(l.changePassword), findsNothing);
        expect(find.descendant(of: panel, matching: find.byType(Scaffold)),
            findsNothing);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(panel, findsNothing);
        expect(rows, findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Reauthentication requires masked input and can be cancelled', (
    t,
  ) async {
    await t.pumpWidget(app(const PasswordChallenge('test@example.com')));
    await t.pumpAndSettle();
    final text = find.byType(TextField);
    final input = t.widget<TextField>(text);
    expect(input.obscureText, isTrue);
    expect(input.enableSuggestions, isFalse);
    expect(input.enableIMEPersonalizedLearning, isFalse);
    expect(t.widget<PanelButton>(find.byType(PanelButton)).tap, isNull);
    await t.enterText(text, 'test-only');
    await t.pump();
    expect(t.widget<PanelButton>(find.byType(PanelButton)).tap, isNotNull);
    await t.tap(find.byType(TextButton));
    await t.pumpAndSettle();
    expect(find.byType(PasswordChallenge), findsNothing);
  });
}
