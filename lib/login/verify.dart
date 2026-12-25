import 'package:cortex/loading.dart';
// verify.dart

import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/app.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../notifications/introvert.dart';
import '../reconcile.dart';

import '../theme.dart';
import '../initialization.dart';
import 'package:cortex/l10n/app_localizations.dart';

part 'verify/countdown.dart';
part 'verify/reminders.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final String username;
  final String userId;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.username,
    required this.userId,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  late IntrovertNotificationService _notificationService;
  static const int totalVerificationDuration = 86400;
  int _remainingSeconds = totalVerificationDuration;
  Timer? _countdownTimer;
  Timer? _emailCheckTimer;
  bool _isVerified = false;
  bool _isResendLoading = false;
  bool _isContinuing = false;

  /// Securely saves the user's credentials after they register, ensuring the
  /// "Remember Me" feature works correctly from the very first launch.
  Future<void> _saveRememberMeState() async {
    final secureStorage = const FlutterSecureStorage();
    await secureStorage.write(key: 'remember_me', value: 'true');
    await secureStorage.write(key: 'email', value: widget.email);
    await secureStorage.delete(key: 'password');
    dev.log('[EmailVerification] Updated session preferences.',
        name: 'EmailVerification');
  }

  /// Navigates the user to the main app.
  /// The user document is guaranteed to exist by the time this screen is reached,
  /// so this function is now a simple, direct navigator.
  Future<void> _continueToApp() async {
    if (_isContinuing) return;
    if (!mounted) return;

    setState(() => _isContinuing = true);
    _cancelTimers();

    try {
      dev.log(
          '[Continue] User chose to continue without verification. Navigating to MainScreen.',
          name: 'EmailVerification');

      await _saveRememberMeState();

      if (mounted) {
        Provider.of<AppInitializer>(context, listen: false)
            .completeVerificationState();
      }
    } catch (e, st) {
      dev.log('[Continue] Unexpected error during navigation.',
          name: 'EmailVerification', stackTrace: st);
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        _notificationService.showNotification(
            message: l10n.authError, type: NotificationType.error);
        setState(() => _isContinuing = false);
        _startTimers();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _notificationService =
        Provider.of<IntrovertNotificationService>(context, listen: false);
    _initializeRemainingTime();
    _startTimers();
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  Future<void> _resendVerificationEmail() async {
    final l10n = AppLocalizations.of(context)!;
    if (!mounted) return;
    setState(() => _isResendLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("User is not signed in.");
      }
      final userDocRef =
          FirebaseFirestore.instance.collection('users').doc(widget.userId);
      final docSnapshot = await userDocRef.get();
      final int verifyAttempts =
          docSnapshot.exists ? (docSnapshot.data()?['verifyAttempts'] ?? 0) : 0;
      if (verifyAttempts >= 2) {
        _notificationService.showNotification(
          message: l10n.maxResendLimitReached,
          type: NotificationType.error,
        );
        return;
      }
      dev.log('Attempting to resend verification email...',
          name: 'EmailVerification');
      await user.sendEmailVerification();
      dev.log('Verification email sent successfully.',
          name: 'EmailVerification');
      await userDocRef.update({
        'verifyAttempts': FieldValue.increment(1),
      });
      dev.log('Incremented verifyAttempts to ${verifyAttempts + 1}.',
          name: 'EmailVerification');
      await _initializeRemainingTime();
      _notificationService.showNotification(
        message: l10n.linkSent,
        type: NotificationType.success,
      );
    } on FirebaseAuthException catch (e) {
      dev.log('Error resending verification email: ${e.code}',
          name: 'EmailVerification');
      if (e.code == 'too-many-requests') {
        _notificationService.showNotification(
            message: l10n.tooManyRequests,
            type: NotificationType.error);
      } else {
        _notificationService.showNotification(
            message: l10n.authError,
            type: NotificationType.error);
      }
    } catch (e) {
      dev.log('Unknown error during resend.',
          name: 'EmailVerification');
      _notificationService.showNotification(
          message: l10n.authError,
          type: NotificationType.error);
    } finally {
      if (mounted) {
        setState(() => _isResendLoading = false);
      }
    }
  }

  String _formatTime(int totalSeconds) {
    final hours = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeight = constraints.maxHeight;
            final availableWidth = constraints.maxWidth;
            return Center(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: availableHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const Spacer(flex: 2),
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: -availableHeight * 0.21,
                              left: -availableWidth * 0.2,
                              child: Transform.rotate(
                                angle: -80 * pi / 180,
                                child: Container(
                                  width: availableWidth * 1.2,
                                  height: availableWidth * 1.2,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryColor
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(
                                        availableWidth * 0.15),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: availableWidth * 0.8,
                              height: availableWidth * 0.75,
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: Image.asset(
                                    'assets/icons/verification.png'),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(flex: 2),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: availableWidth * 0.1),
                          child: Text(
                            appLocalizations.verifyYourEmail,
                            style: TextStyle(
                              fontSize: availableHeight * 0.035,
                              fontWeight: FontWeight.bold,
                              color:
                                  Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        SizedBox(height: availableHeight * 0.01),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: availableWidth * 0.06),
                          child: RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: availableHeight * 0.02,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color,
                              ),
                              children: [
                                TextSpan(
                                    text:
                                        '${appLocalizations.pleaseCheckYourEmail} '),
                                TextSpan(
                                  text: widget.email,
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodyLarge
                                          ?.color),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(flex: 2),
                        if (!_isVerified) ...[
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: availableWidth * 0.1),
                            child: SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.senaryColor,
                                  padding: EdgeInsets.symmetric(
                                      vertical: availableHeight * 0.022),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: _isResendLoading
                                    ? null
                                    : _resendVerificationEmail,
                                child: _isResendLoading
                                    ? SizedBox(
                                        height: availableHeight * 0.02,
                                        width: availableHeight * 0.02,
                                        child: ActionShimmer(color: AppColors.primaryColor),
                                      )
                                    : Text(
                                        appLocalizations.resendCode,
                                        style: TextStyle(
                                            color: AppColors.primaryColor,
                                            fontSize: availableHeight * 0.02,
                                            fontWeight: FontWeight.bold),
                                      ),
                              ),
                            ),
                          ),
                          SizedBox(height: availableHeight * 0.01),
                          // "Continue without verification" button - **MODIFIED**
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: availableWidth * 0.1),
                            child: TextButton(
                              onPressed: _isContinuing ? null : _continueToApp,
                              // **CHANGED**
                              child: _isContinuing // **CHANGED**
                                  ? SizedBox(
                                      // Show a small loader
                                      height: availableHeight * 0.02,
                                      width: availableHeight * 0.02,
                                      child: ActionShimmer(color: AppColors.primaryColor.inverted),
                                    )
                                  : Text(
                                      appLocalizations
                                          .verificationScreenContinueWithoutVerification,
                                      style: TextStyle(
                                        fontSize: availableHeight * 0.02,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primaryColor.inverted,
                                      ),
                                    ),
                            ),
                          ),
                          SizedBox(height: availableHeight * 0.01),
                          Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: availableHeight * 0.02),
                            child: Text(
                              appLocalizations.verificationScreenWarning,
                              style: TextStyle(
                                  fontSize: availableHeight * 0.017,
                                  color: AppColors.primaryColor.inverted),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          AnimatedTime(
                            time: _formatTime(_remainingSeconds),
                            style: TextStyle(
                              fontSize: availableHeight * 0.025,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(flex: 1),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _updateView(void Function() change) => setState(change);
}
