// lib/initialization.dart
//
// Provides the `AppInitializer` service, which acts as the central brain for
// the application's startup and lifecycle state management. It is responsible
// for handling authentication, checking server status, and managing background
// synchronization tasks without blocking the user interface.

import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/plan_copy.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/reconcile.dart';
import 'package:cortex/referral.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/settings/services/auth.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:upgrader/upgrader.dart';

import 'cache.dart';
import 'chat/services/moderator.dart';
import 'crash_report.dart';
import 'internet.dart';
import 'l10n/app_localizations.dart';
import 'library/backend/download/download.dart';
import 'login/anonymous.dart';
import 'maintenance.dart';
import 'notifications/extrovert.dart';
import 'tasks/service.dart';
import 'arts/video_preview.dart';
import 'notifications/introvert.dart';

part 'initialization/startup.dart';
part 'initialization/account.dart';
part 'initialization/routing.dart';

/// Defines the possible high-level states of the application.
enum AppStatus {
  needsOnboarding,
  initializing,
  needsLogin,
  needsVerification,
  ready,
  maintenance,
  updateRequired,
}

/// A custom messages class for Upgrader to use the app's localization.
class AppUpgraderMessages extends UpgraderMessages {
  final AppLocalizations appLocalizations;

  AppUpgraderMessages({required this.appLocalizations});

  @override
  String? message(UpgraderMessage messageKey) {
    switch (messageKey) {
      case UpgraderMessage.title:
        return appLocalizations.updateRequiredTitle;
      case UpgraderMessage.body:
        return appLocalizations.updateRequiredMessage;
      case UpgraderMessage.buttonTitleUpdate:
        return appLocalizations.updateNowButton;
      default:
        return super.message(messageKey);
    }
  }
}

/// Browser-safe system language code.
///
/// `Platform.localeName` throws `UnsupportedError` on web, so the resolved
/// platform dispatcher locale is used there instead.
String get _systemLanguageCode => kIsWeb
    ? PlatformDispatcher.instance.locale.languageCode.split('_').first
    : Platform.localeName.split('_').first;

/// The core service for managing the application's lifecycle and state.
class AppInitializer with ChangeNotifier {
  AppStatus _status = AppStatus.initializing;

  AppStatus get status => _status;
  User? _currentUser;

  User? get currentUser => _currentUser;
  Map<String, dynamic>? _verificationScreenData;

  Map<String, dynamic>? get verificationScreenData => _verificationScreenData;

  bool _isFalOffline = false;
  bool get isFalOffline => _isFalOffline;

  StreamSubscription<DocumentSnapshot>? _falStatusSubscription;

  /// Completer that is completed once essential core services are ready.
  /// UI components can await this future before touching those services.
  final Completer<void> _coreServicesReadyCompleter = Completer<void>();

  Future<void> get onCoreServicesReady => _coreServicesReadyCompleter.future;

  Upgrader? _upgrader;

  Upgrader get upgrader {
    _upgrader ??= Upgrader(debugLogging: kDebugMode);
    return _upgrader!;
  }

  void configureUpgrader(AppLocalizations l10n) {
    _upgrader ??= Upgrader(
      messages: AppUpgraderMessages(appLocalizations: l10n),
      debugLogging: kDebugMode,
    );
  }

  /// Flag used to prevent authStateChanges from running user flow checks
  /// during an active registration flow.
  bool _isRegistering = false;

  void setRegistrationStatus(bool isRegistering) {
    _isRegistering = isRegistering;
    if (!isRegistering) {
      // authStateChanges may have emitted while registration was suppressed.
      _currentUser = FirebaseAuth.instance.currentUser;
      if (_currentUser != null) {
        _userProvider.listenToUserData(_currentUser!);
      }
      _runInBackground(_determineUserFlow);
    }
  }

  /// Flag used to indicate a deliberate sign-out is in progress. This prevents
  /// the offline check from blocking a user-initiated sign-out.
  bool _isSigningOut = false;

  /// Mutex to prevent concurrent _determineUserFlow() executions.
  bool _isDeterminingFlow = false;

  // Auth changes ignored during registration must be reconciled after an
  // in-flight startup/user flow releases its mutex.
  bool _rerunUserFlowWhenIdle = false;

  /// Flag used to follow post startup tasks.
  bool _isPostStartupTasksRunning = false;

  final AuthService _authService;
  final ModelService _modelService;
  final ExtrovertNotificationService _extrovertNotificationService;
  final InternetProvider _internetProvider;
  final UserProvider _userProvider;

  AppInitializer({
    required AppStatus initialStatus,
    required this._authService,
    required this._modelService,
    required this._extrovertNotificationService,
    required IntrovertNotificationService introvertNotificationService,
    required this._internetProvider,
    required this._userProvider,
  }) : _status = initialStatus {
    debugPrint("AppInitializer: Instantiated with initial status: $_status");
  }

  void _updateStatus(AppStatus newStatus) {
    final bool statusChanged = _status != newStatus;
    if (statusChanged) {
      _status = newStatus;
      debugPrint("AppInitializer: Status changed to $_status");
    }

    if (_status == AppStatus.ready &&
        !_isPostStartupTasksRunning &&
        !_coreServicesReadyCompleter.isCompleted) {
      debugPrint(
        "[AppInitializer] Status became READY. Triggering post-startup tasks.",
      );
      _runInBackground(_performPostStartupTasks);
    }

    if (statusChanged) {
      notifyListeners();
    }
  }

  /// Forces the app into offline mode and re-evaluates the user flow.
  /// This allows users to bypass the maintenance screen.
  Future<void> bypassMaintenanceMode() async {
    debugPrint(
      "[AppInitializer] Bypassing maintenance mode (forcing offline)...",
    );
    _internetProvider.setForceOffline(true);
    // Give a small delay to ensure the provider notifies listeners (though likely synchronous)
    // and for the UI to potentially react if needed, but mainly to ensure state consistency.
    await Future.delayed(const Duration(milliseconds: 100));
    await _determineUserFlow();
  }

  void requestEmailVerification({
    required String email,
    required String userId,
    String? username,
  }) {
    _verificationScreenData = {
      'email': email,
      'userId': userId,
      'username': username ?? '',
    };
    _updateStatus(AppStatus.needsVerification);
  }

  /// Entry point for the application initialization pipeline.
  Future<void> initialize() async {
    dev.log("[AppInitializer] Phase 1: Fast Start. Status: $_status");

    // 1. Check Connectivity IMMEDIATELY.
    await _internetProvider.checkInternetConnection();

    // [STARTUP PERF] Non-blocking model fetch — UI renders immediately with
    // stub model data from SharedPreferences. ChatSessionProvider hydrates
    // when the catalog arrives via refreshModelAfterCatalogLoad().
    // This saves 1-3s on cold start (network latency for Firestore fetch).
    final sysLocale = _systemLanguageCode;
    unawaited(
      _modelService
          .getModels(langCode: sysLocale)
          .then((_) {
            dev.log("[AppInitializer] Model catalog loaded successfully");
          })
          .catchError((e) {
            dev.log(
              "[AppInitializer] Model fetch failed (will retry later): $e",
            );
          }),
    );

    // [STARTUP PERF] Removed blocking Future.wait for Update & Maintenance.
    // They are now correctly scheduled in _performPostStartupTasks() to unblock the UI instantly.

    if (_status == AppStatus.ready) {
      dev.log(
        "[AppInitializer] User exists locally. UI will render. Scheduling background tasks.",
      );
      _listenToAuthStateChanges();
    } else {
      _listenToAuthStateChanges();
      if (_status != AppStatus.initializing) {
        _runInBackground(_determineUserFlow);
      }
    }
  }

  StreamSubscription<User?>? _authSubscription;

  /// Handles the complete, orchestrated user sign-out process centrally.
  Future<void> signOut() async {
    debugPrint("AppInitializer: Starting orchestrated sign-out process.");

    _isSigningOut = true;
    try {
      // Cancel the auth subscription to be recreated when we return to login
      _authSubscription?.cancel();
      _authSubscription = null;
      await _falStatusSubscription?.cancel();
      _falStatusSubscription = null;

      // STEP 1: Application-level data cleanup.
      _modelService.clearAllCache();
      CacheService.clearAll();
      ArtVideoPreview.clearCache();

      // Only delete auth-related keys, not the entire secure storage
      const secureStorage = FlutterSecureStorage();
      await Future.wait([
        secureStorage.delete(key: 'email'),
        secureStorage.delete(key: 'password'),
        secureStorage.delete(key: 'remember_me'),
      ]);
      try {
        for (final task in await TaskService().load()) {
          if (task.notificationId != null) {
            await _extrovertNotificationService.cancelTaskReminder(
              task.notificationId!,
            );
          }
        }
      } catch (_) {
        debugPrint('Local reminder cleanup failed');
      }
      await _extrovertNotificationService.clearUserTokenOnSignOut();
      await FileDownloadHelper().cancelAllPendingDownloads();

      // STEP 2: Sign out from auth providers.
      await _authService.signOutFromProviders();
      await _ensureFirebaseAuthSessionCleared();

      // STEP 3: Clear local user-bound state only after auth session is closed.
      await _userProvider.clearDataOnSignOut();
      CreditsManager.instance.dispose();

      _currentUser = null;

      debugPrint(
        "AppInitializer: Sign-out complete. Restarting in anonymous mode.",
      );

      // STEP 4: Re-evaluate user flow to trigger anonymous login
      await _determineUserFlow();
    } catch (e) {
      debugPrint("AppInitializer: Error during sign out: $e");
      await _determineUserFlow();
    } finally {
      await Future.delayed(const Duration(milliseconds: 500));
      _isSigningOut = false;
      // Re-attach the auth listener now that sign-out is complete
      _listenToAuthStateChanges();
    }
  }

  /// Orchestrates the post-onboarding sequence:
  /// Re-evaluates the user flow and navigates accordingly.
  Future<void> completeOnboarding() => _accountCompleteOnboarding();

  /// Completes the verification flow and explicitly moves to the ready state.
  /// This must be used instead of direct navigator pushes to keep the routing lifecycle alive.
  void completeVerificationState() => _accountCompleteVerificationState();


  void _publishChanges() => notifyListeners();
}
