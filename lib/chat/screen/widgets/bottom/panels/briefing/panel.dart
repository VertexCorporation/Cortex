part of '../briefing.dart';

class _BriefingPanelContent extends StatefulWidget {
  final String message;
  final bool isPremiumUpgradeMessage;
  final bool isPremiumStyling;

  const _BriefingPanelContent({
    super.key,
    required this.message,
    required this.isPremiumUpgradeMessage,
    required this.isPremiumStyling,
  });

  @override
  State<_BriefingPanelContent> createState() => _BriefingPanelContentState();
}

class _BriefingPanelContentState extends State<_BriefingPanelContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;
  late final Animation<double> _shineAnimation;
  Timer? _shineStartTimer;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _shineAnimation = Tween<double>(begin: -1.5, end: 1.5).animate(
      CurvedAnimation(parent: _shineController, curve: Curves.easeInOut),
    );

    _shineStartTimer = Timer(const Duration(seconds: 1), () {
      if (mounted) _shineController.forward(from: 0.0);
    });

    _timer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _shineController.forward(from: 0.0);
      }
    });
  }

  @override
  void dispose() {
    _shineStartTimer?.cancel();
    _shineController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  List<TextSpan> _parseMessage(String message, TextStyle defaultStyle) {
    final List<TextSpan> spans = [];
    final RegExp exp = RegExp(r'\*\*(.*?)\*\*');
    int start = 0;
    for (final match in exp.allMatches(message)) {
      if (match.start > start) {
        spans.add(TextSpan(
            text: message.substring(start, match.start), style: defaultStyle));
      }
      spans.add(TextSpan(
        text: match.group(1),
        style: defaultStyle.copyWith(fontWeight: FontWeight.bold),
      ));
      start = match.end;
    }
    if (start < message.length) {
      spans.add(TextSpan(text: message.substring(start), style: defaultStyle));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(0.0, CortexDesign.readingWidth);
    final bool isTablet = screenWidth >= CortexDesign.medium;
    final message = widget.message.trim();

    if (message.isEmpty) {
      return const SizedBox.shrink();
    }

    final double fontSize = isTablet ? screenWidth * 0.022 : 14.0;
    final double paddingHorizontal = isTablet ? screenWidth * 0.03 : 20.0;
    final double paddingVertical = isTablet ? screenWidth * 0.02 : 12.0;
    final double borderRadius = isTablet ? screenWidth * 0.015 : 12.0;

    // The user requested that if the user is NOT subscribed, the briefing
    // ALWAYS gets premium styling. Tapping anywhere dismisses the panel.
    final bool showPremiumStyling = widget.isPremiumStyling;

    final Color baseColor = AppColors.premium.withValues(alpha: 0.15);
    final Color backgroundColor =
        Color.alphaBlend(baseColor, AppColors.background);
    final Color contentColor = AppColors.premium;
    final Color borderColor = baseColor.withValues(alpha: 0.8);

    final boxDecoration = BoxDecoration(
      color: showPremiumStyling ? backgroundColor : AppColors.background,
      border: Border.fromBorderSide(BorderSide(
          color: showPremiumStyling ? borderColor : AppColors.border)),
      borderRadius: BorderRadius.all(Radius.circular(borderRadius)),
      boxShadow: const [
        BoxShadow(
          color: Colors.black12,
          blurRadius: 8,
          offset: Offset(0, 4),
        ),
      ],
    );

    final textStyle = TextStyle(
      fontSize: fontSize,
      color:
          showPremiumStyling ? contentColor : AppColors.primaryColor.inverted,
    );

    // Use sparkle icon for premium upgrades or video block, otherwise warning
    final bool useSparkleIcon = widget.isPremiumUpgradeMessage ||
        widget.message == AppLocalizations.of(context)!.videoPremiumWarning;

    Widget innerContent = Container(
      padding: EdgeInsets.symmetric(
          vertical: paddingVertical, horizontal: paddingHorizontal),
      child: Row(
        children: [
          SvgPicture.asset(
            useSparkleIcon
                ? 'assets/icons/sparkle.svg'
                : 'assets/icons/warning.svg',
            colorFilter: ColorFilter.mode(
              showPremiumStyling
                  ? contentColor
                  : AppColors.primaryColor.inverted,
              BlendMode.srcIn,
            ),
            width: CortexDesign.icon,
            height: CortexDesign.icon,
          ),
          SizedBox(width: isTablet ? screenWidth * 0.02 : 12.0),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: _parseMessage(message, textStyle),
              ),
            ),
          ),
        ],
      ),
    );

    // The whole panel is dismissible via the enclosing GestureDetector;
    // tapping it never navigates, it fades the briefing away.
    Widget content;

    if (showPremiumStyling) {
      content = Stack(
        children: [
          Container(
            decoration: boxDecoration,
            child: innerContent,
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(borderRadius),
                child: AnimatedBuilder(
                  animation: _shineAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset:
                          Offset(screenWidth * _shineAnimation.value, 0.0),
                      child: child,
                    );
                  },
                  child: Container(
                    width: screenWidth * 0.2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.2),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                        stops: const [0.1, 0.5, 0.9],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      content = Container(
        decoration: boxDecoration,
        child: innerContent,
      );
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      child: content,
    );
  }
}
