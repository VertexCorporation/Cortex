part of '../backend.dart';

extension _LoginBackendServiceAccount on LoginBackendService {
  Future<LoginResult> _accountLoginWithEmail({
    required BuildContext context,
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();

    if (!await InternetService().hasInternet()) {
      return LoginNetworkError();
    }

    try {
      final userCredential = await withSecondFactor(
        () =>
            _auth.signInWithEmailAndPassword(email: email, password: password),
      );
      final user = userCredential.user;
      if (user == null) {
        throw FirebaseAuthException(code: 'user-not-found-after-signin');
      }

      await _handleSessionPersistence(email, rememberMe);
      // Removed redundant user.reload() for optimization.
      // The user object from signInWithEmailAndPassword is fresh enough for our needs.

      if (!user.emailVerified) {
        dev.log(
          '[Auth.Login] User email not verified. Triggering verification flow.',
          name: 'LoginBackend',
        );

        final initializer = Provider.of<AppInitializer>(
          navigatorKey.currentContext!,
          listen: false,
        );
        initializer.requestEmailVerification(
          email: user.email!,
          userId: user.uid,
        );

        _safeTokenSync(extrovertNotificationService);

        return LoginSuccess(user);
      }

      dev.log(
        '[Auth.Login] User verified. Running post-login tasks.',
        name: 'LoginBackend',
      );

      _safeTokenSync(extrovertNotificationService);

      return LoginSuccess(user);
    } on FirebaseAuthException catch (e) {
      dev.log(
        '[Auth.Login] FirebaseAuthException: ${e.code}',
        name: 'LoginBackend',
      );
      switch (e.code) {
        case 'invalid-credential':
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-verification-code':
          unawaited(Devices.recordFailure(email));
          return LoginInvalidCredentials();
        case 'user-disabled':
          return LoginUserDisabled();
        case 'network-request-failed':
          return LoginNetworkError();
        default:
          return LoginUnknownError();
      }
    } catch (e, st) {
      dev.log(
        '[Auth.Login] Generic error',
        name: 'LoginBackend',
        stackTrace: st,
      );
      return LoginUnknownError();
    }
  }

  Future<RegistrationResult> _accountRegisterWithEmail({
    required BuildContext context,
    required String username,
    required String email,
    required String password,
  }) async {
    final extrovertNotificationService = context
        .read<ExtrovertNotificationService>();
    final userProvider = context.read<UserProvider>();
    final initializer = Provider.of<AppInitializer>(
      navigatorKey.currentContext!,
      listen: false,
    );

    if (!await InternetService().hasInternet()) {
      return RegistrationNetworkError();
    }

    try {
      initializer.setRegistrationStatus(true);

      final availability = await _checkUsernameAvailability(username);

      if (availability == UsernameStatus.invalid) {
        initializer.setRegistrationStatus(false);
        return RegistrationInvalidUsername();
      }

      if (availability != UsernameStatus.available) {
        initializer.setRegistrationStatus(false);
        if (availability == UsernameStatus.taken) {
          return RegistrationUsernameTaken();
        }
        // Username check failed (functions/internal/network). Don't mislabel as "taken".
        return RegistrationUnknownError();
      }

      // --- ASYNC GAP 2 ---
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user;
      if (user == null) {
        throw FirebaseAuthException(code: 'user-creation-returned-null');
      }

      // Fulcrum polls briefly after account creation. Start the write first.
      _postUsernameSuggestion(uid: user.uid, username: username).ignore();
      userProvider.listenToUserData(user);
      CreditsManager.instance.listenToCredits(userProvider);
      dev.log(
        '[Auth.Register] Manually attached UserProvider & CreditsManager listeners for new user.',
        name: 'LoginBackend',
      );

      _safeTokenSync(extrovertNotificationService);

      // Fire and forget independent network tasks to reduce waiting time.
      user.sendEmailVerification().ignore();

      dev.log(
        '[Auth.Register] Verification email and profile suggestion requested.',
        name: 'LoginBackend',
      );

      initializer.requestEmailVerification(
        email: email,
        userId: user.uid,
        username: username,
      );

      return RegistrationSuccess();
    } on FirebaseAuthException catch (e) {
      dev.log(
        '[Auth.Register] FirebaseAuthException: ${e.code}',
        name: 'LoginBackend',
      );
      switch (e.code) {
        case 'email-already-in-use':
          return RegistrationEmailInUse();
        case 'weak-password':
          return RegistrationWeakPassword();
        case 'network-request-failed':
          return RegistrationNetworkError();
        default:
          return RegistrationUnknownError();
      }
    } catch (e, st) {
      dev.log(
        '[Auth.Register] Generic error',
        name: 'LoginBackend',
        stackTrace: st,
      );
      return RegistrationUnknownError();
    } finally {
      try {
        initializer.setRegistrationStatus(false);
      } catch (_) {
        dev.log(
          'Warning: Initializer disposed before registration lock could be released.',
        );
      }
    }
  }
}
