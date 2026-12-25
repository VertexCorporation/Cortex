import 'package:cortex/security/devices.dart';
import 'package:cortex/security/identity.dart';
// lib/login/backend.dart
// It's good practice to have a more generic name if it might handle more than just login in the future.

import 'dart:async';

import 'package:cortex/security/google.dart';

import 'dart:developer' as dev;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../internet.dart';

import 'package:provider/provider.dart';

import '../initialization.dart';
import '../main.dart';
import '../notifications/extrovert.dart';
import '../notifications/introvert.dart';
import '../referral.dart';
import 'anonymous.dart';

import 'package:flutter/services.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/server/credits.dart';

part 'backend/account.dart';
part 'backend/federated.dart';

// --- Result Classes (Unchanged, they are perfect) ---

/// Represents the exhaustive set of outcomes for an email/password login attempt.
sealed class LoginResult {}

class LoginSuccess extends LoginResult {
  final User user;

  LoginSuccess(this.user);
}

class LoginInvalidCredentials extends LoginResult {}

class LoginUserDisabled extends LoginResult {}

class LoginNetworkError extends LoginResult {}

class LoginUnknownError extends LoginResult {}

/// Represents the exhaustive set of outcomes for a registration attempt.
sealed class RegistrationResult {}

class RegistrationSuccess extends RegistrationResult {}

class RegistrationUsernameTaken extends RegistrationResult {}

class RegistrationEmailInUse extends RegistrationResult {}

class RegistrationWeakPassword extends RegistrationResult {}

class RegistrationNetworkError extends RegistrationResult {}

class RegistrationUnknownError extends RegistrationResult {}

class RegistrationInvalidUsername extends RegistrationResult {}

enum UsernameStatus { available, taken, invalid, error }

/// Represents the exhaustive set of outcomes for a Google Sign-In attempt.
sealed class GoogleSignInResult {}

class GoogleSignInSuccess extends GoogleSignInResult {
  final User user;

  GoogleSignInSuccess(this.user);
}

bool isMissingSocialAccount(Object error) {
  final code = switch (error) {
    FirebaseAuthException e => e.code,
    FirebaseFunctionsException e => e.code,
    PlatformException e => e.code,
    _ => '',
  };
  return const {
    'user-not-found',
    'account-not-found',
    'no-account',
    'no-such-user',
    'no-registered-account',
  }.contains(code.toLowerCase().replaceAll('_', '-').replaceFirst('auth/', ''));
}

class GoogleAccountMissing extends GoogleSignInResult {}

class AppleAccountMissing extends AppleSignInResult {}

class GoogleSignInFailure extends GoogleSignInResult {}

class GoogleSignInCancelled extends GoogleSignInResult {}

class GoogleSignInNetworkError extends GoogleSignInResult {}

/// Represents the outcomes for an anonymous sign-in attempt.
sealed class AnonymousSignInResult {}

class AnonymousSignInSuccess extends AnonymousSignInResult {
  final User user;

  AnonymousSignInSuccess(this.user);
}

class AnonymousSignInNetworkError extends AnonymousSignInResult {}

class AnonymousSignInFailure extends AnonymousSignInResult {}

/// Represents the exhaustive set of outcomes for an Apple Sign-In attempt.
sealed class AppleSignInResult {}

class AppleSignInSuccess extends AppleSignInResult {
  final User user;

  AppleSignInSuccess(this.user);
}

class AppleSignInFailure extends AppleSignInResult {}

class AppleSignInCancelled extends AppleSignInResult {}

class AppleSignInNetworkError extends AppleSignInResult {}

/// A service class that encapsulates all backend authentication logic.
///
/// This class is completely decoupled from the UI. Its sole responsibility is to
/// communicate with backend services (Firebase, etc.) and return a strongly-typed
/// result object. It does not manage UI state like loading indicators.
class LoginBackendService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(
    region: 'europe-west1',
  );
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  /// Handles the entire email and password login flow.
  Future<LoginResult> loginWithEmail({
    required BuildContext context,
    required String email,
    required String password,
    required bool rememberMe,
  }) => _accountLoginWithEmail(
    context: context,
    email: email,
    password: password,
    rememberMe: rememberMe,
  );

  /// Handles the entire user registration flow.
  Future<RegistrationResult> registerWithEmail({
    required BuildContext context,
    required String username,
    required String email,
    required String password,
  }) => _accountRegisterWithEmail(
    context: context,
    username: username,
    email: email,
    password: password,
  );

  /// Handles the entire Google Sign-In flow, aligned with the latest documentation.
  Future<GoogleSignInResult> signInWithGoogle({
    required BuildContext context,
    required IntrovertNotificationService notificationService,
  }) => _federatedSignInWithGoogle(
    context: context,
    notificationService: notificationService,
  );

  /// Handles the anonymous sign-in flow.
  Future<AnonymousSignInResult> signInAnonymously({
    required BuildContext context,
    required IntrovertNotificationService notificationService,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();

    if (!await InternetService().hasInternet()) {
      notificationService.showNotification(
        message: l10n.noInternetConnection,
        type: NotificationType.error,
      );
      return AnonymousSignInNetworkError();
    }

    try {
      final UserCredential userCredential = await _auth.signInAnonymously();
      final User? user = userCredential.user;

      if (user == null) {
        throw FirebaseAuthException(code: 'anonymous-user-null');
      }

      await AnonymousDeviceEntitlement.instance.registerIfAnonymous(user);
      _safeTokenSync(extrovertNotificationService);

      dev.log('[Auth.Anonymous] Signed in anonymously.', name: 'LoginBackend');

      return AnonymousSignInSuccess(user);
    } catch (e, st) {
      dev.log(
        '[Auth.Anonymous] Error during anonymous sign-in',
        name: 'LoginBackend',
        stackTrace: st,
      );

      notificationService.showNotification(
        message: l10n.authError,
        type: NotificationType.error,
      );
      return AnonymousSignInFailure();
    }
  }

  /// Handles the Apple Sign-In flow.
  /// Uses FirebaseAuth's Apple provider to avoid "missing initial state" issues caused by web redirects.
  Future<AppleSignInResult> signInWithApple({
    required BuildContext context,
    required IntrovertNotificationService notificationService,
  }) => _federatedSignInWithApple(
    context: context,
    notificationService: notificationService,
  );

  /// Upgrades an anonymous account by linking it with Email/Password.
  /// Triggers the Cloud Function 'completeAnonymousRegistration' upon success.
  Future<RegistrationResult> linkAnonymousWithEmail({
    required BuildContext context,
    required String username,
    required String email,
    required String password,
  }) async {
    final user = _auth.currentUser;
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();

    if (user == null || !user.isAnonymous) return RegistrationUnknownError();

    if (!await InternetService().hasInternet()) {
      return RegistrationNetworkError();
    }

    try {
      final availability = await _checkUsernameAvailability(username);
      if (availability == UsernameStatus.invalid) {
        return RegistrationInvalidUsername();
      }
      if (availability == UsernameStatus.error) {
        return RegistrationUnknownError();
      }
      if (availability == UsernameStatus.taken) {
        return RegistrationUsernameTaken();
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.linkWithCredential(credential);

      final callable = _functions.httpsCallable(
        'completeAnonymousRegistration',
      );
      await callable.call({'username': username});

      _safeTokenSync(extrovertNotificationService);

      return RegistrationSuccess();
    } on FirebaseAuthException catch (e) {
      dev.log('[Auth.Link] Error: ${e.code}', name: 'LoginBackend');
      switch (e.code) {
        case 'email-already-in-use':
        case 'credential-already-in-use':
          return RegistrationEmailInUse();
        case 'weak-password':
          return RegistrationWeakPassword();
        case 'network-request-failed':
          return RegistrationNetworkError();
        default:
          return RegistrationUnknownError();
      }
    } catch (e) {
      dev.log('[Auth.Link] Generic error', name: 'LoginBackend');
      return RegistrationUnknownError();
    }
  }

  // --- Private Helper Methods ---

  Future<void> _postUsernameSuggestion({
    required String uid,
    String? username,
  }) async {
    try {
      final String? referrerId = await ReferralHandler.getSavedReferrerId();
      final expirationTime = DateTime.now().add(const Duration(hours: 1));

      await _firestore.collection('usernameSuggestions').doc(uid).set({
        'username': username,
        'invitedBy': referrerId,
        'expireAt': Timestamp.fromDate(expirationTime),
      });
      dev.log(
        '[Auth.Suggestion] Posted suggestion for UID: $uid',
        name: 'LoginBackend',
      );
      if (referrerId != null) {
        ReferralHandler.clearSavedReferrerId();
      }
    } catch (error) {
      dev.log(
        '[Auth.Suggestion] WARNING: Failed to post username suggestion. The backend will self-heal.',
        name: 'LoginBackend',
      );
    }
  }

  Future<UsernameStatus> _checkUsernameAvailability(String username) async {
    try {
      final callable = _functions.httpsCallable('isUsernameAvailable');
      final result = await callable.call<Map<String, dynamic>>({
        'username': username,
      });
      final available = result.data['available'] as bool? ?? false;
      return available ? UsernameStatus.available : UsernameStatus.taken;
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'invalid-argument') {
        dev.log('[UsernameCheck] Invalid argument', name: 'LoginBackend');
        return UsernameStatus.invalid;
      }
      dev.log(
        '[UsernameCheck] FirebaseFunctionsException: ${e.code}',
        name: 'LoginBackend',
      );
      return UsernameStatus.error;
    } catch (e) {
      dev.log('[UsernameCheck] Generic error', name: 'LoginBackend');
      return UsernameStatus.error;
    }
  }

  Future<void> _handleSessionPersistence(String email, bool rememberMe) async {
    if (rememberMe) {
      await _secureStorage.write(key: 'email', value: email);
      await _secureStorage.delete(key: 'password');
      await _secureStorage.write(key: 'remember_me', value: 'true');
    } else {
      // Don't wipe unrelated keys (tokens, device state, etc.).
      await Future.wait([
        _secureStorage.delete(key: 'email'),
        _secureStorage.delete(key: 'password'),
        _secureStorage.delete(key: 'remember_me'),
      ]);
    }
  }

  /// A safe way to sync the token.
  /// It waits briefly to allow backend triggers (Cloud Functions) to create
  /// the user document in Firestore, preventing 'permission-denied' errors.
  void _safeTokenSync(ExtrovertNotificationService service) {
    service.syncTokenAfterLogin().ignore();
  }
}
