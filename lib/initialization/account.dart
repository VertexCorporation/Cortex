part of '../initialization.dart';

extension _AppInitializerAccount on AppInitializer {
  /// Verifies the Firebase session and waits for its Firestore profile.
  /// A missing or temporarily unreadable profile is not proof that the Auth
  /// session is invalid; UserProvider retries its profile listener.
  Future<void> _verifyUserSessionRemote() async {
    try {
      dev.log("[AppInitializer] Verifying remote session...");
      await _currentUser!.reload();
      _currentUser = FirebaseAuth.instance.currentUser;

      if (_currentUser == null) {
        await signOut();
        return;
      }

      // Load fresh data (Credits, etc.)
      _userProvider.listenToUserData(_currentUser!);

      // Wait for the profile without invalidating the Firebase Auth session.
      if (_currentUser!.emailVerified) {
        final docExists = await _waitForUserDocument(_currentUser!.uid);
        if (!docExists) {
          dev.log(
            "[AppInitializer] Profile is not available yet; preserving the verified Firebase session.",
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      // Handle token expiration or corruption here (as discussed before)
      final bool isCorruptSessionError =
          e.code == 'unknown' &&
          (e.message?.contains('Json conversion failed') == true ||
              e.message?.contains('403') == true);

      if (isCorruptSessionError ||
          e.code == 'user-token-expired' ||
          e.code == 'user-disabled') {
        dev.log(
          "[AppInitializer] Remote verification failed (${e.code}). Logging out.",
        );
        await signOut();
      }
    } catch (e) {
      dev.log("[AppInitializer] Remote verification warning: $e");
      // If internet is flaky, we stay in 'ready' state (Offline mode).
    }
  }

  /// Performs a blocking check for the server's maintenance status.
  ///
  /// Returns `true` and updates the app status if maintenance is active,
  /// otherwise returns `false`.
  Future<bool> _checkServerStatus() async {
    // If we are offline (or forced offline), we shouldn't be blocked by server maintenance.
    if (!_internetProvider.isConnected) {
      return false;
    }

    final bool isMaintenance = await checkMaintenanceMode();

    if (isMaintenance) {
      if (kDebugMode) {
        debugPrint(
          "[AppInitializer] Server is in maintenance, but bypassing due to kDebugMode.",
        );
      } else {
        _updateStatus(AppStatus.maintenance);
        return true;
      }
    }

    _extrovertNotificationService.schedulePendingNotification();
    return false;
  }

  void _listenToAuthStateChanges() {
    if (_isSigningOut) {
      return;
    }

    // [BUG FIX] Prevent duplicate listeners if this is called multiple times
    if (_authSubscription != null) {
      return;
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((
      User? user,
    ) async {
      if (_isRegistering) {
        dev.log(
          "Auth State Listener: Ignoring auth change because a registration is in progress.",
        );
        return;
      }

      final previousUser = _currentUser;
      _currentUser = user;
      if (user != null && previousUser != null && previousUser.uid != user.uid) {
        CacheService.clearAll();
        ArtVideoPreview.clearCache();
        CreditsManager.instance.dispose();
      }

      // If we're mid sign-out and offline, ignore a null user to avoid
      // flickering state transitions due to connectivity noise.
      if (!_isSigningOut &&
          !_internetProvider.isConnected &&
          _status == AppStatus.ready &&
          user == null) {
        debugPrint(
          'Auth State Listener: Offline and in ready state. '
          'Ignoring null user from auth stream to maintain session.',
        );
        return;
      }

      if (user == null) {
        if (_isSigningOut) {
          debugPrint(
            'Auth State Listener: Sign-out in progress. Ignoring null user event.',
          );
          return;
        }
        debugPrint(
          'Auth State Listener: User signed out. Disposing credits listener and clearing user data.',
        );
        _falStatusSubscription?.cancel();
        _falStatusSubscription = null;
        CreditsManager.instance.dispose();
        _userProvider.clearDataOnSignOut();
        _determineUserFlow();
      } else {
        debugPrint(
          'Auth State Listener: User signed in. Initializing credits and user data listeners.',
        );
        if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
          debugPrint(
            'Auth State Listener: Ignoring stale signed-in event for ${user.uid}.',
          );
          return;
        }
        _startFalStatusListener();
        CreditsManager.instance.listenToCredits(_userProvider);
        _userProvider.listenToUserData(user);
        _determineUserFlow();
      }
    });
  }

  void _startFalStatusListener() {
    final user = FirebaseAuth.instance.currentUser;
    if (!_internetProvider.isConnected ||
        _falStatusSubscription != null ||
        user == null ||
        user.isAnonymous) {
      return;
    }

    _falStatusSubscription = FirebaseFirestore.instance
        .collection('server')
        .doc('main')
        .snapshots()
        .listen(
          (snapshot) {
            if (!snapshot.exists) return;

            final isOffline = snapshot.data()?['isFalOffline'] ?? false;
            if (_isFalOffline != isOffline) {
              _isFalOffline = isOffline;
              _publishChanges();
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('[AppInitializer] Fal status listener paused: $error');

            final isPermissionDenied = error.toString().contains(
              'permission-denied',
            );
            if (!isPermissionDenied) {
              reportError(error, stackTrace, reason: 'FalStatusListener');
            }
            _falStatusSubscription?.cancel();
            _falStatusSubscription = null;
          },
        );
  }

  Future<void> _registerAnonymousEntitlement(User user) async {
    if (!user.isAnonymous) return;

    try {
      await AnonymousDeviceEntitlement.instance.registerIfAnonymous(user);
    } catch (e, s) {
      debugPrint(
        "AppInitializer: Anonymous entitlement registration failed: $e",
      );
      reportError(e, s, reason: "AnonymousDeviceEntitlement");
    }
  }

  Future<void> _ensureFirebaseAuthSessionCleared() async {
    if (FirebaseAuth.instance.currentUser == null) {
      return;
    }

    debugPrint(
      "AppInitializer: Firebase user still present after signOut(). Waiting for auth state to settle.",
    );

    try {
      await FirebaseAuth.instance
          .authStateChanges()
          .firstWhere((user) => user == null)
          .timeout(const Duration(seconds: 3));
      return;
    } on TimeoutException {
      debugPrint(
        "AppInitializer: Auth stream did not emit null in time. Retrying hard Firebase signOut.",
      );
      await FirebaseAuth.instance.signOut().timeout(const Duration(seconds: 5));
      await FirebaseAuth.instance
          .authStateChanges()
          .firstWhere((user) => user == null)
          .timeout(const Duration(seconds: 3));
    }

    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      throw StateError(
        "Firebase session is still active after sign-out retry (uid: ${currentUser.uid}).",
      );
    }
  }

  Future<void> _accountCompleteOnboarding() async {
    debugPrint(
      "AppInitializer: Onboarding completed. Resuming normal user flow.",
    );
    await _determineUserFlow();
  }

  void _accountCompleteVerificationState() {
    debugPrint(
      "AppInitializer: Verification completed. Setting status to ready.",
    );
    _updateStatus(AppStatus.ready);
  }
}
