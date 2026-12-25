part of '../meet.dart';

class _OnboardingContentPage extends StatefulWidget {
  final _OnboardingPageData data;
  final VoidCallback onAnimationComplete;
  final PageController pageController;

  const _OnboardingContentPage({
    super.key,
    required this.data,
    required this.onAnimationComplete,
    required this.pageController,
  });

  @override
  State<_OnboardingContentPage> createState() => _OnboardingContentPageState();
}

class _OnboardingContentPageState extends State<_OnboardingContentPage>
    with TickerProviderStateMixin {
  late AnimationController _mainController;
  late AnimationController _slideController;

  late Animation<Offset> _textSlideAnimation;
  late Animation<double> _textFadeAnimation;
  late Animation<Offset> _imageSlideAnimation;
  late Animation<double> _imageFadeAnimation;

  bool _showSwipePrompt = false;

  @override
  void initState() {
    super.initState();
    _mainController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    )..repeat();

    // Staggered animations for a more fluid feel
    _textSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _mainController,
            curve: const Interval(0.2, 0.7, curve: Curves.easeOutCubic),
          ),
        );
    _textFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.2, 0.7, curve: Curves.easeOut),
      ),
    );
    _imageSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _mainController,
            curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
          ),
        );
    _imageFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _mainController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onAnimationComplete(); // Enable swiping/tapping immediately.

        // Delay the appearance of the swipe prompt for a better UX.
        Future.delayed(const Duration(milliseconds: 750), () {
          if (mounted) {
            setState(() => _showSwipePrompt = true);
          }
        });
      }
    });

    _mainController.forward();
  }

  @override
  void dispose() {
    _mainController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_showSwipePrompt) {
      widget.pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableHeight = constraints.maxHeight;
        final double availableWidth = constraints.maxWidth;

        // Same layout ratio as the original version:
        // - Top 60%: text
        // - Bottom 40%: visible part of image (only top 60% of full image is shown)
        final double textContainerHeight = availableHeight * 0.60;
        final double imageVisibleHeight = availableHeight * 0.40;

        // We want only 60% of the image to be visible inside imageVisibleHeight.
        // So: imageVisibleHeight = imageHeight * 0.60  ->  imageHeight = imageVisibleHeight / 0.60
        final double imageHeight = imageVisibleHeight * .75;
        final double imageOverflow = imageHeight - imageVisibleHeight;

        // Base font sizes derived from text container height, then clamped.
        double titleFontSize = (textContainerHeight * 0.12).clamp(22.0, 38.0);
        double descFontSize = (textContainerHeight * 0.055).clamp(14.0, 19.0);
        final double promptIconSize = (descFontSize * 1.1).clamp(16.0, 20.0);
        final double swipeFontSize = (textContainerHeight * 0.035).clamp(
          12.0,
          16.0,
        );

        return GestureDetector(
          onTap: _nextPage,
          child: Stack(
            children: [
              // IMAGE at the bottom, with only its top 60% visible (bottom clipped).
              Positioned(
                bottom: -imageOverflow / 2,
                left: 0,
                right: 0,
                child: FadeTransition(
                  opacity: _imageFadeAnimation,
                  child: SlideTransition(
                    position: _imageSlideAnimation,
                    child: Center(
                      child: CortexMascot(
                        size: imageHeight,
                        pose: widget.data.imageAsset,
                        color: AppColors.primaryColor.inverted,
                      ),
                    ),
                  ),
                ),
              ),

              // TEXT block at the top 60% of the screen.
              SizedBox(
                height: textContainerHeight,
                width: availableWidth,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    availableWidth * 0.10,
                    textContainerHeight * 0.06,
                    availableWidth * 0.10,
                    0,
                  ),
                  child: FadeTransition(
                    opacity: _textFadeAnimation,
                    child: SlideTransition(
                      position: _textSlideAnimation,
                      child: Center(
                        // FittedBox ensures the whole text block always fits
                        // into the reserved height without needing scroll.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: availableWidth * 0.86,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Title
                                Text(
                                  widget.data.title,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: titleFontSize,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryColor.inverted,
                                  ),
                                ),
                                SizedBox(height: textContainerHeight * 0.04),

                                // Description
                                Text(
                                  widget.data.description,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: descFontSize,
                                    color: AppColors.tertiaryColor,
                                    height: 1.5,
                                  ),
                                ),
                                SizedBox(height: textContainerHeight * 0.06),

                                // Swipe hint
                                AnimatedOpacity(
                                  opacity: _showSwipePrompt ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 500),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        AppLocalizations.of(context)!
                                            .swipeToContinue,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: swipeFontSize,
                                          color: AppColors.tertiaryColor,
                                        ),
                                      ),
                                      SizedBox(
                                        height: textContainerHeight * 0.015,
                                      ),
                                      _buildFlowingArrows(promptIconSize),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFlowingArrows(double iconSize) {
    const int arrowCount = 3;
    final double animationWidth = iconSize * 2.5;
    final double totalTravelDistance = animationWidth + iconSize;
    final double fadeStartPoint = animationWidth - iconSize;
    final double fadeEndPoint = animationWidth;

    return SizedBox(
      width: animationWidth,
      height: iconSize,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _slideController,
          builder: (context, child) {
            return Stack(
              children: List.generate(arrowCount, (i) {
                final double offsetValue =
                    (_slideController.value + (i / arrowCount)) % 1.0;
                final double leftPosition =
                    (offsetValue * totalTravelDistance) - iconSize;

                double opacity = 1.0;
                if (leftPosition + (iconSize / 2) > fadeStartPoint) {
                  final double fadeProgress =
                      (leftPosition + (iconSize / 2) - fadeStartPoint) /
                      (fadeEndPoint - fadeStartPoint);
                  opacity = (1.0 - fadeProgress).clamp(0.0, 1.0);
                }

                return Positioned(
                  left: leftPosition,
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.rotate(
                      angle: -math.pi / 2,
                      child: SvgPicture.asset(
                        'assets/icons/arrov.svg',
                        width: CortexDesign.icon,
                        height: CortexDesign.icon,
                        colorFilter: ColorFilter.mode(
                          AppColors.action,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
