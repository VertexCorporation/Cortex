import 'package:cortex/brand/icon.dart';
import 'package:cortex/design.dart';

import '../../login/upgrade.dart';
import '../../navigation.dart';
import '../widgets/panel.dart';
// lib/settings/sections/header.dart

import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../l10n/app_localizations.dart';
import '../../theme.dart';
import '../providers/general.dart';
import '../../server/subscription.dart';

/// A self-contained, animated painter for creating a rotating gradient border.
/// It is used by `ProfileHeaderSection` to indicate a subscription status.
class AnimatedBorderPainter extends CustomPainter {
  final double animationValue;

  AnimatedBorderPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 2.5;
    final Rect rect = Offset.zero & size;
    final double radius = size.width / 2;
    final Paint paint = Paint()
      ..shader = SweepGradient(
        colors: AppColors.animatedBorderGradientColors,
        startAngle: 0.0,
        endAngle: 2 * pi,
        transform: GradientRotation(animationValue),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(Offset(radius, radius), radius - strokeWidth / 2, paint);
  }

  @override
  bool shouldRepaint(covariant AnimatedBorderPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

/// A widget that displays the user's profile header by consuming data from `SettingsGeneralProvider`.
///
/// This component is responsible for displaying the user's avatar, name, email,
/// and any subscription or special status badges. It manages its own animation for the
/// subscriber border, starting and stopping it based on changes in the user's
/// active subscription status sourced directly from the provider.
class ProfileHeaderSection extends StatefulWidget {
  const ProfileHeaderSection({super.key});

  @override
  State<ProfileHeaderSection> createState() => _ProfileHeaderSectionState();
}

class _ProfileHeaderSectionState extends State<ProfileHeaderSection>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;
  bool _isAnimationInitialized = false;

  /// Stores the last known subscribed state to detect when the animation
  /// state needs to change. This variable is a side-effect manager, not a
  /// data source for the UI.
  bool _lastKnownSubscribed = false;

  @override
  void initState() {
    super.initState();
    // Animation is initialized in `didChangeDependencies` to ensure the provider
    // is available when the initial check is performed.
  }

  /// Manages the animation's lifecycle as a side-effect of provider data changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final generalProvider = Provider.of<SettingsGeneralProvider>(context);

    // Read the definitive subscription state directly from the provider's getter.
    final bool newSubscribed =
        generalProvider.subscription.isPaid &&
        !MediaQuery.disableAnimationsOf(context);

    // Compare with the last known state to decide if the animation needs to change.
    if (newSubscribed != _lastKnownSubscribed) {
      if (newSubscribed && !_isAnimationInitialized) {
        _initializeAnimation(); // User is now an active subscriber.
      } else if (!newSubscribed && _isAnimationInitialized) {
        _disposeAnimation(); // Subscription is no longer active.
      }
      // Update the state detector for the next change.
      _lastKnownSubscribed = newSubscribed;
    }
  }

  void _initializeAnimation() {
    if (_isAnimationInitialized) return;
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _animation = Tween<double>(
      begin: 0,
      end: 2 * pi,
    ).animate(_animationController);
    // Use `setState` only to rebuild and show the animation.
    if (mounted) setState(() => _isAnimationInitialized = true);
  }

  void _disposeAnimation() {
    if (_isAnimationInitialized) {
      _animationController.dispose();
      if (mounted) setState(() => _isAnimationInitialized = false);
    }
  }

  @override
  void dispose() {
    // Ensure the animation controller is disposed to prevent memory leaks.
    if (_isAnimationInitialized) {
      _animationController.dispose();
    }
    super.dispose();
  }

  String _getSubscriptionLabel(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.plus:
        return "Plus";
      case SubscriptionTier.pro:
        return "Pro";
      case SubscriptionTier.ultra:
        return "Ultra";
      case SubscriptionTier.free:
        return "";
    }
  }

  Widget _buildBadge(BuildContext context, IconData icon, String label) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.025,
        vertical: screenHeight * 0.006,
      ),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VertexIcon(
            icon,
            color: AppColors.primaryColor.inverted,
            size: CortexDesign.icon,
          ),
          SizedBox(width: screenWidth * 0.015),
          Text(
            label,
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    // Needed for theme & localization updates
    context.watch<ThemeProvider>();
    final l10n = AppLocalizations.of(context)!; // Add localization access

    // Use `context.watch` to listen for changes and get the latest data.
    final generalProvider = context.watch<SettingsGeneralProvider>();

    // The UI is now driven directly by the provider's state.
    final userData = generalProvider.userData;
    final subscription = generalProvider.subscription;
    final subscriptionTier = subscription.effectiveTier;
    final isSubscribed = subscription.isPaid;

    // --- ANONYMOUS LOGIC ---
    final isAnonymous = generalProvider.isAnonymous;

    // Safely extract data with fallbacks.
    final String displayName;
    final String email;

    if (isAnonymous) {
      displayName = l10n.guest;
      email = l10n.prefGuest;
    } else {
      displayName =
          FirebaseAuth.instance.currentUser?.displayName ??
          userData?['username'] as String? ??
          l10n.user;
      email =
          FirebaseAuth.instance.currentUser?.email ??
          userData?['email'] as String? ??
          '...';
    }

    final isAlphaUser = userData?['alphaUser'] as bool? ?? false;

    const avatarSize = 50.0;

    Widget avatar = Container(
      width: avatarSize,
      height: avatarSize,
      padding: const EdgeInsets.all(3.0),
      child: CircleAvatar(
        radius: avatarSize / 2.2,
        foregroundImage:
            isAnonymous || FirebaseAuth.instance.currentUser?.photoURL == null
            ? null
            : NetworkImage(FirebaseAuth.instance.currentUser!.photoURL!),
        backgroundColor: AppColors.background,
        child: Text(
          isAnonymous
              ? (displayName.isNotEmpty
                    ? displayName.characters.first.toUpperCase()
                    : '?')
              : (displayName.isNotEmpty
                    ? displayName.characters.first.toUpperCase()
                    : 'U'),
          style: TextStyle(
            fontSize: avatarSize / 2.5,
            color: AppColors.primaryColor.inverted,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );

    // Conditionally wrap the avatar with the animation if the subscription is active.
    if (isSubscribed &&
        _isAnimationInitialized &&
        !MediaQuery.disableAnimationsOf(context)) {
      avatar = AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          return CustomPaint(
            painter: AnimatedBorderPainter(animationValue: _animation.value),
            child: child,
          );
        },
        child: avatar,
      );
    }

    return SettingGroup([
      Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.primaryColor.inverted,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.4,
                    ),
                  ),
                  Text(
                    email,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.quinaryColor,
                      fontSize: 13,
                    ),
                  ),
                  if (isSubscribed || isAlphaUser)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          if (isSubscribed)
                            _buildBadge(
                              context,
                              Icons.star_rounded,
                              _getSubscriptionLabel(subscriptionTier),
                            ),
                          if (isAlphaUser)
                            _buildBadge(context, Icons.explore, 'Alpha'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (isAnonymous) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .34,
                ),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.action.inverted,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => navigateToScreen(
                    const UpgradeAccountScreen(showLoginFirst: true),
                    direction: const Offset(0, 1),
                  ),
                  child: Text(l10n.logIn, textAlign: TextAlign.center),
                ),
              ),
            ],
          ],
        ),
      ),
    ]);
  }
}
