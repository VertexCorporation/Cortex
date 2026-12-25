part of '../appbar.dart';

// --- 2. DUAL ACTION PILL (The Morphing Button) ---
class DualActionPill extends StatelessWidget {
  final bool isDual;
  final Widget mainIcon; // Right side (New Chat / Flux)
  final Widget? secondaryIcon; // Left side (Share)
  final VoidCallback onMainTap;
  final VoidCallback? onSecondaryTap;
  final double size;

  const DualActionPill({
    super.key,
    required this.isDual,
    required this.mainIcon,
    this.secondaryIcon,
    required this.onMainTap,
    this.onSecondaryTap,
    this.size = CortexDesign.control,
  });

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final invertedColor = AppColors.primaryColor.inverted;
    final Color backgroundColor = CortexGlass.fill;
    final Color borderColor = CortexGlass.line;
    final Color splashColor = invertedColor.withValues(alpha: 0.1);

    // Using 16.0 to match AppBarButton's radius
    const double radius = CortexDesign.radius;

    return GlassClip(
      radius: BorderRadius.circular(radius),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutBack,
        // Bouncy expansion
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // --- LEFT BUTTON (Secondary / Share) ---
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                alignment: Alignment.centerRight,
                child: isDual
                    ? Row(
                        children: [
                          SizedBox(
                            width: size,
                            height: size,
                            child: InkWell(
                              onTap: () {
                                CortexHaptics.lightImpact();
                                onSecondaryTap?.call();
                              },
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(radius),
                                bottomLeft: Radius.circular(radius),
                              ),
                              splashColor: splashColor,
                              highlightColor: splashColor.withValues(alpha: 0.05),
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: secondaryIcon ?? const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                          // --- DIVIDER ---
                          Container(
                            width: 1,
                            height: size * 0.6, // Slightly shorter for elegance
                            color: borderColor,
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),

              // --- RIGHT BUTTON (Main / New Chat / Flux) ---
              SizedBox(
                width: size,
                height: size,
                child: InkWell(
                  onTap: () {
                    CortexHaptics.lightImpact();
                    onMainTap();
                  },
                  borderRadius: isDual
                      ? const BorderRadius.only(
                          topRight: Radius.circular(radius),
                          bottomRight: Radius.circular(radius),
                        )
                      : BorderRadius.circular(radius),
                  splashColor: splashColor,
                  highlightColor: splashColor.withValues(alpha: 0.05),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: mainIcon,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- 3. BACK BUTTON ---
class _BackButton extends StatelessWidget {
  final double buttonSize;
  final double iconSize;
  final VoidCallback onPressed;

  const _BackButton({
    required this.buttonSize,
    required this.iconSize,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;
    final double rotationAngle = isRtl ? -math.pi / 2 : math.pi / 2;

    return AppBarButton(
      size: buttonSize,
      onTap: onPressed,
      child: Transform.rotate(
        angle: rotationAngle,
        child: SvgPicture.asset(
          'assets/icons/arrov.svg',
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted,
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }
}

// --- 4. AXON TOGGLE BUTTON ---
class _AxonToggleButton extends StatefulWidget {
  final double buttonSize;
  final double iconSize;
  final VoidCallback onPressed;

  const _AxonToggleButton({
    required this.buttonSize,
    required this.iconSize,
    required this.onPressed,
  });

  @override
  State<_AxonToggleButton> createState() => _AxonToggleButtonState();
}

class _AxonToggleButtonState extends State<_AxonToggleButton> {
  bool _isActivated = false;
  Animation<double>? _axonAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mainScreen = context.findAncestorStateOfType<MainScreenState>();

    if (mainScreen != null) {
      _axonAnimation?.removeListener(_onAxonStateChanged);
      _axonAnimation = mainScreen.axonAnimation;
      _axonAnimation?.addListener(_onAxonStateChanged);
      _onAxonStateChanged();
    }
  }

  @override
  void dispose() {
    _axonAnimation?.removeListener(_onAxonStateChanged);
    super.dispose();
  }

  void _onAxonStateChanged() {
    if (_axonAnimation == null) return;
    final bool isOpen = _axonAnimation!.value > 0.01;
    if (_isActivated != isOpen) {
      setState(() {
        _isActivated = isOpen;
      });
    }
  }

  void _handleTap() {
    CortexHaptics.mediumImpact();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return AppBarButton(
      size: widget.buttonSize,
      enableHaptic: false,
      onTap: _handleTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeInOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return ScaleTransition(
            scale: animation,
            child: FadeTransition(
              opacity: animation,
              child: child,
            ),
          );
        },
        child: SvgPicture.asset(
          _isActivated
              ? 'assets/icons/on/axon.svg'
              : 'assets/icons/off/axon.svg',
          key: ValueKey<bool>(_isActivated),
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted,
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }
}

// --- 5. ANIMATED TITLE WIDGET ---
class _AnimatedTitleWrapper extends StatefulWidget {
  final Widget child;
  final ScrollController? controller;

  const _AnimatedTitleWrapper({
    required this.child,
    this.controller,
  });

  @override
  State<_AnimatedTitleWrapper> createState() => _AnimatedTitleWrapperState();
}

class _AnimatedTitleWrapperState extends State<_AnimatedTitleWrapper> {
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  @override
  void didUpdateWidget(_AnimatedTitleWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onScroll);
      widget.controller?.addListener(_onScroll);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    _checkVisibility();
  }

  void _checkVisibility() {
    if (widget.controller == null || !widget.controller!.hasClients) return;
    if (!mounted) return;

    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double dynamicThreshold = screenHeight * 0.025;
    final double offset = widget.controller!.offset;
    final bool shouldBeVisible = offset <= dynamicThreshold;

    if (_isVisible != shouldBeVisible) {
      setState(() {
        _isVisible = shouldBeVisible;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller == null) {
      return widget.child;
    }
    return AnimatedOpacity(
      opacity: _isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      child: widget.child,
    );
  }
}

// --- 6. STANDARD PILL BUTTON ---
class AppBarButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final double size;
  final bool isTitle;
  final bool enableHaptic;

  const AppBarButton({
    super.key,
    required this.child,
    required this.onTap,
    this.size = CortexDesign.control,
    this.isTitle = false,
    this.enableHaptic = true,
  });

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final invertedColor = AppColors.primaryColor.inverted;
    final Color backgroundColor = CortexGlass.fill;
    final Color borderColor = CortexGlass.line;
    final Color splashColor = invertedColor.withValues(alpha: 0.1);

    const double radius = CortexDesign.radius;

    return GlassClip(
      radius: BorderRadius.circular(radius),
      child: Container(
        width: isTitle ? null : size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: () {
              if (enableHaptic) CortexHaptics.lightImpact();
              onTap();
            },
            borderRadius: BorderRadius.circular(radius),
            splashColor: splashColor,
            highlightColor: splashColor.withValues(alpha: 0.05),
            child: Container(
              alignment: Alignment.center,
              padding: isTitle
                  ? const EdgeInsets.symmetric(horizontal: 20)
                  : EdgeInsets.zero,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
