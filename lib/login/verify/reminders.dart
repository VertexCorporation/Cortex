part of '../verify.dart';

extension _EmailVerificationScreenStateReminders on _EmailVerificationScreenState {
  void _startTimers() {
    // Ensure any existing timers are cancelled before starting new ones to prevent duplicates.
    _countdownTimer?.cancel();
    _emailCheckTimer?.cancel();

    // This timer is for the UI countdown display. It doesn't make network calls.
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        if (mounted) {
          _updateView(() => _remainingSeconds--);
        }
      } else {
        timer.cancel(); // Stop the countdown when it reaches zero.
      }
    });

    // This timer periodically checks if the user's email has been verified.
    // This is where the network call happens and where the error must be handled.
    _emailCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      // THE FIX IS IMPLEMENTED HERE:
      // We wrap the entire network-dependent logic in a try-catch block
      // to gracefully handle potential network failures without crashing the app.
      Future(() async {
        try {
          final user = FirebaseAuth.instance.currentUser;

          // Safety check: If for some reason the user is no longer signed in,
          // stop the timer to prevent further errors.
          if (user == null) {
            dev.log(
                '[EmailVerification] User is null, stopping verification check.',
                name: 'EmailVerification');
            timer.cancel();
            return;
          }

          // This is the network request that was causing the crash.
          // It fetches the latest user data from Firebase servers.
          await user.reload();

          // After reload(), we need to get the updated user object instance.
          final freshUser = FirebaseAuth.instance.currentUser;

          // Check the verification status on the fresh user object.
          if (freshUser != null && freshUser.emailVerified) {
            dev.log(
                '[EmailVerification] Email has been successfully verified.',
                name: 'EmailVerification');
            _handleVerified(); // Trigger navigation to the main app
            timer.cancel(); // Stop this timer as its job is done.
          }
        } on FirebaseAuthException catch (e) {
          // This block specifically catches Firebase-related exceptions.
          if (e.code == 'network-request-failed') {
            // This is the expected error when the device is offline.
            // We log it for debugging but do not crash the app. The timer will simply try again.
            dev.log(
                '[EmailVerification] Network request failed while checking email status. Will retry.',
                name: 'EmailVerification');
          } else {
            // Log other potential Firebase errors (e.g., 'user-token-expired') for diagnostics.
            dev.log(
                '[EmailVerification] A Firebase error occurred during verification check: ${e.code}',
                name: 'EmailVerification');
          }
        } catch (e) {
          // This is a general catch-all for any other unexpected errors,
          // ensuring the application remains stable under all circumstances.
          dev.log(
              '[EmailVerification] A generic error occurred during verification check.',
              name: 'EmailVerification');
        }
      });
    });
  }

  /// Handles successful email verification.
  void _handleVerified() {
    if (!_isVerified) {
      _updateView(() => _isVerified = true);
      _cancelTimers();
      dev.log(
          'Email successfully verified. Preparing to navigate to MainScreen.',
          name: 'EmailVerification');

      _navigateToMainScreenAfterVerification();
    }
  }

  /// Saves user state, runs purchase reconciliation, and then navigates.
  Future<void> _navigateToMainScreenAfterVerification() async {
    await _saveRememberMeState();

    dev.log(
        '[EmailVerification] Running purchase reconciliation after successful verification.',
        name: 'EmailVerification');
    await reconcileAndSyncPurchases();

    if (mounted) {
      Provider.of<AppInitializer>(context, listen: false)
          .completeVerificationState();
    }
  }

  void _cancelTimers() {
    _countdownTimer?.cancel();
    _emailCheckTimer?.cancel();
  }

  Future<void> _initializeRemainingTime() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      if (doc.exists && doc.data()?['createdAt'] != null) {
        final Timestamp createdAtTimestamp = doc.data()!['createdAt'];
        final DateTime createdAt = createdAtTimestamp.toDate();
        final int verifyAttempts = doc.data()?['verifyAttempts'] ?? 0;
        final DateTime deadline =
            createdAt.add(Duration(hours: 24 * (verifyAttempts + 1)));
        final remaining = deadline.difference(DateTime.now()).inSeconds;
        if (mounted) {
          _updateView(() {
            _remainingSeconds = remaining > 0 ? remaining : 0;
          });
        }
      }
    } catch (e) {
      dev.log('Error fetching user creation data.',
          name: 'EmailVerification');
      if (mounted) {
        _updateView(() {
          _remainingSeconds = _EmailVerificationScreenState.totalVerificationDuration;
        });
      }
    }
  }
}
