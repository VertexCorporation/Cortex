part of '../settings.dart';

class _PremiumButton extends StatefulWidget {
  final String text;
  final String iconPath;
  final bool hasBorder;
  final double borderRadius;
  final double? horizontalPadding;
  final VoidCallback onPressed;

  const _PremiumButton({
    required this.text,
    required this.onPressed,
    this.iconPath = 'assets/icons/sparkle.svg',
    this.hasBorder = true,
    this.borderRadius = 10.0,
    this.horizontalPadding,
  });

  @override
  State<_PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<_PremiumButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;
  late final Animation<double> _shineAnimation;

  @override
  void initState() {
    super.initState();
    // 1 second active animation duration
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    // Sweep from left (-1.5) to right (1.5)
    _shineAnimation = Tween<double>(begin: -1.5, end: 1.5).animate(
      CurvedAnimation(parent: _shineController, curve: Curves.easeInOut),
    );

    // Loop logic: Play -> Wait 1s -> Play again
    _shineController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            _shineController.forward(from: 0.0);
          }
        });
      }
    });

    // Initial start delay
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) _shineController.forward();
    });
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    // If not animating for some reason (and not completed waiting), force start
    if (!_shineController.isAnimating &&
        _shineController.status != AnimationStatus.completed) {
      _shineController.forward();
    }

    final screenWidth = MediaQuery.of(context).size.width;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashFactory: InkRipple.splashFactory,
        splashColor: AppColors.primaryColor.inverted.withValues(alpha: .24),
        highlightColor: AppColors.primaryColor.inverted.withValues(alpha: .10),
        onTap: () {
          CortexHaptics.lightImpact();
          widget.onPressed();
        },
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Stack(
          children: [
            // Paint on the material so the ripple stays above the tint.
            Ink(
              padding: EdgeInsets.symmetric(
                horizontal: widget.horizontalPadding ?? screenWidth * 0.04,
                vertical: screenWidth * 0.03,
              ),
              decoration: BoxDecoration(
                // Unified background color
                color: AppColors.premium.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(widget.borderRadius),
                // Unified border
                border: widget.hasBorder
                    ? Border.all(color: AppColors.premium, width: 1)
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      SvgPicture.asset(
                        height: CortexDesign.icon,
                        widget.iconPath,
                        width: CortexDesign.icon,
                        colorFilter: ColorFilter.mode(
                          AppColors.premium,
                          BlendMode.srcIn,
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.04),
                      Text(
                        widget.text,
                        style: TextStyle(
                          color: AppColors.premium, // Premium Gold Text
                          fontSize: screenWidth * 0.041,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  VertexIcon(
                    Icons.arrow_forward_ios,
                    color: AppColors.premium,
                    size: CortexDesign.icon,
                  ),
                ],
              ),
            ),

            // 2. SHINE OVERLAY
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                child: AnimatedBuilder(
                  animation: _shineAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(screenWidth * _shineAnimation.value, 0.0),
                      child: child,
                    );
                  },
                  child: Container(
                    width: screenWidth * 0.4, // Width of the light beam
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.4),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                        stops: const [0.1, 0.5, 0.9],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
