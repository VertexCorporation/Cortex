part of '../backend.dart';

extension _LoginBackendServiceFederated on LoginBackendService {
  Future<GoogleSignInResult> _federatedSignInWithGoogle({
    required BuildContext context,
    required IntrovertNotificationService notificationService,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();

    try {
      final credential = await requestGoogleCredential();
      UserCredential userCredential;
      final currentUser = _auth.currentUser;
      bool wasAnonymousLinked = false;

      if (currentUser != null && currentUser.isAnonymous) {
        try {
          userCredential = await currentUser.linkWithCredential(credential);
          wasAnonymousLinked = true;
          dev.log(
            '[Auth.Google] Successfully linked anonymous account.',
            name: 'LoginBackend',
          );

          final callable = _functions.httpsCallable(
            'completeAnonymousRegistration',
          );
          await callable.call();
        } on FirebaseAuthException catch (e) {
          if (e.code == 'credential-already-in-use') {
            dev.log(
              '[Auth.Google] Credential already in use. Falling back to signIn.',
              name: 'LoginBackend',
            );
            userCredential = await withSecondFactor(
              () => _auth.signInWithCredential(credential),
            );
          } else {
            rethrow;
          }
        }
      } else {
        userCredential = await withSecondFactor(
          () => _auth.signInWithCredential(credential),
        );
      }

      final User? user = userCredential.user;
      if (user == null) {
        throw Exception("Firebase sign in with Google returned a null user.");
      }

      // --- Post-login logic ---
      final bool isNewUser =
          userCredential.additionalUserInfo?.isNewUser ?? false;
      if (isNewUser || wasAnonymousLinked) {
        _postUsernameSuggestion(uid: user.uid, username: user.displayName);
      }

      await _secureStorage.write(key: 'remember_me', value: 'true');
      await _secureStorage.write(key: 'email', value: user.email);

      _safeTokenSync(extrovertNotificationService);

      dev.log('[Auth.Google] Sign-in complete.', name: 'LoginBackend');
      return GoogleSignInSuccess(user);
    } catch (e, st) {
      if (isMissingSocialAccount(e)) return GoogleAccountMissing();

      if (e is PlatformException && e.code == 'network_error') {
        dev.log(
          '[Auth.Google] Network error during Google Sign-In',
          name: 'LoginBackend',
          stackTrace: st,
        );
        notificationService.showNotification(
          message: l10n.noInternetConnection,
          type: NotificationType.error,
        );
        // A failed account-add attempt must not revoke the active session.
        return GoogleSignInNetworkError();
      }

      if (e is GoogleSignInException &&
          e.code == GoogleSignInExceptionCode.unknownError) {
        dev.log(
          '[Auth.Google] Credential Manager framework error. '
          'User may retry.',
          name: 'LoginBackend',
        );
        notificationService.showNotification(
          message: l10n.authError,
          type: NotificationType.error,
        );
        return GoogleSignInFailure();
      }

      if ((e is GoogleSignInException &&
              e.code == GoogleSignInExceptionCode.canceled) ||
          (e is PlatformException && e.code == 'sign_in_canceled') ||
          (e is FirebaseAuthException && e.code == 'canceled')) {
        dev.log(
          '[Auth.Google] Sign-in cancelled by the user.',
          name: 'LoginBackend',
        );
        return GoogleSignInCancelled();
      }

      dev.log(
        '[Auth.Google] Unexpected error during Google Sign-In',
        name: 'LoginBackend',
        stackTrace: st,
      );
      notificationService.showNotification(
        message: l10n.authError,
        type: NotificationType.error,
      );
      return GoogleSignInFailure();
    }
  }

  Future<AppleSignInResult> _federatedSignInWithApple({
    required BuildContext context,
    required IntrovertNotificationService notificationService,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();

    try {
      // 1) Use Firebase's native provider flow
      final appleProvider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');

      final currentUser = FirebaseAuth.instance.currentUser;
      UserCredential userCredential;
      bool wasAnonymousLinked = false;

      if (currentUser != null && currentUser.isAnonymous) {
        try {
          userCredential = await currentUser.linkWithProvider(appleProvider);
          wasAnonymousLinked = true;
          dev.log(
            '[Auth.Apple] Successfully linked anonymous account.',
            name: 'LoginBackend',
          );

          final callable = _functions.httpsCallable(
            'completeAnonymousRegistration',
          );
          await callable.call();
        } on FirebaseAuthException catch (e) {
          if (e.code == 'credential-already-in-use' && e.credential != null) {
            dev.log(
              '[Auth.Apple] Credential already in use. Falling back to signIn.',
              name: 'LoginBackend',
            );
            userCredential = await withSecondFactor(
              () => FirebaseAuth.instance.signInWithCredential(e.credential!),
            );
          } else {
            rethrow;
          }
        }
      } else {
        userCredential = await withSecondFactor(
          () => FirebaseAuth.instance.signInWithProvider(appleProvider),
        );
      }

      final User? user = userCredential.user;
      if (user == null) {
        throw Exception("Firebase sign in with Apple returned a null user.");
      }

      // 2) Post-login logic
      final bool isNewUser =
          userCredential.additionalUserInfo?.isNewUser ?? false;

      if (isNewUser || wasAnonymousLinked) {
        // Apple provider may set displayName (not guaranteed). Prefer Firebase user fields when available.
        final String? displayName = user.displayName?.trim().isEmpty ?? true
            ? null
            : user.displayName?.trim();

        _postUsernameSuggestion(uid: user.uid, username: displayName).ignore();

        if (displayName != null && displayName.isNotEmpty) {
          await user.updateDisplayName(displayName);
        }
      }

      // 3) Persist session
      await _secureStorage.write(key: 'remember_me', value: 'true');
      if (user.email != null) {
        await _secureStorage.write(key: 'email', value: user.email);
      }

      // 4) Token sync (non-blocking)
      _safeTokenSync(extrovertNotificationService);

      dev.log('[Auth.Apple] Sign-in complete.', name: 'LoginBackend');

      return AppleSignInSuccess(user);
    } catch (e, st) {
      if (isMissingSocialAccount(e)) return AppleAccountMissing();
      if (e is FirebaseAuthException &&
          (e.code == 'network_request_failed' ||
              e.code == 'network-request-failed')) {
        dev.log(
          '[Auth.Apple] Network error during Apple Sign-In.',
          name: 'LoginBackend',
        );
        notificationService.showNotification(
          message: l10n.noInternetConnection,
          type: NotificationType.error,
        );
        return AppleSignInNetworkError();
      }

      if ((e is FirebaseAuthException && e.code == 'canceled') ||
          (e is PlatformException && e.code == 'sign_in_canceled')) {
        dev.log(
          '[Auth.Apple] Sign-in cancelled by user.',
          name: 'LoginBackend',
        );
        return AppleSignInCancelled();
      }

      dev.log(
        '[Auth.Apple] Error during Apple Sign-In',
        name: 'LoginBackend',
        stackTrace: st,
      );

      notificationService.showNotification(
        message: l10n.authError,
        type: NotificationType.error,
      );
      return AppleSignInFailure();
    }
  }
}
