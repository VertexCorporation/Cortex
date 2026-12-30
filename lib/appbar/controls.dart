part of '../appbar.dart';

/// Keep the opacity clock and width independent. On a mid-flight reversal
/// Flutter starts both components at their current values.
class _FluxPillTween extends Tween<Offset> {
  _FluxPillTween(bool expanded)
      : super(end: expanded ? const Offset(1, 1) : Offset.zero);

  @override
  Offset lerp(double t) {
    final from = begin!;
    final to = end!;
    final curve = to.dy > from.dy ? Curves.easeOutCubic : Curves.easeInOutCubic;
    return Offset(
      from.dx + (to.dx - from.dx) * t,
      from.dy + (to.dy - from.dy) * curve.transform(t),
    );
  }
}

// --- 2. DUAL ACTION PILL (The Morphing Button) ---
class DualActionPill extends StatelessWidget {
  final Widget mainIcon;
  final VoidCallback onMainTap;
  final Widget trailing;
  final bool expanded;
  final double size;

  const DualActionPill({
    super.key,
    required this.expanded,
    required this.mainIcon,
    required this.onMainTap,
    required this.trailing,
    this.size = CortexDesign.control,
  });

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final invertedColor = AppColors.primaryColor.inverted;
    final Color backgroundColor = CortexGlass.fill;
    final Color borderColor = CortexGlass.line;
    final Color splashColor = invertedColor.withValues(alpha: 0.1);

    const radius = BorderRadius.all(Radius.circular(CortexDesign.radius));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: expanded ? 250 : 300);

    return TweenAnimationBuilder<Offset>(
      duration: duration,
      tween: _FluxPillTween(expanded),
      builder: (context, motion, _) {
        final t = motion.dx;
        final growth = motion.dy;
        final fade = Curves.easeInOut.transform(t);
        final reveal = const Interval(.08, 1, curve: Curves.easeOut).transform(t);
        final width = size + 1.6 + (size + 1) * growth;
        return GlassClip(
          radius: radius,
          child: SizedBox(
            width: width,
            height: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: radius,
                    border: Border.all(color: borderColor, width: .8),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: .8, top: 0, bottom: 0, width: size,
                        child: InkWell(
                          onTap: () {
                            CortexHaptics.lightImpact();
                            onMainTap();
                          },
                          borderRadius: radius,
                          splashColor: splashColor,
                          highlightColor: splashColor.withValues(alpha: .05),
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: duration,
                              child: mainIcon,
                            ),
                          ),
                        ),
                      ),
                      if (t > 0) ...[
                        Positioned(
                          left: size + .8, top: size * .24,
                          width: 1, height: size * .52,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(1),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  invertedColor.withValues(alpha: .24 * (2 * reveal).clamp(0.0, 1.0)),
                                  invertedColor.withValues(alpha: .24 * (2 * reveal - 1).clamp(0.0, 1.0)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: size + 1.8 + 8 * (1 - growth),
                          top: 0, bottom: 0, width: size,
                          child: IgnorePointer(
                            ignoring: !expanded || t < 1,
                            child: Opacity(opacity: fade, child: trailing),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
