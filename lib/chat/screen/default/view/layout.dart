part of '../view.dart';

extension _ChatEmptyStateStateLayout on _ChatEmptyStateState {
  Widget _layoutBuild(BuildContext context) {
    context.watch<ThemeProvider>();
    context.watch<ChatSessionProvider>();
    final userProvider = context.watch<UserProvider>();
    final String username = userProvider.username;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final l10n = AppLocalizations.of(context)!;
    final bool isTablet = screenWidth >= CortexDesign.medium;
    final bool isDesktop = screenWidth >= CortexDesign.expanded;

    // Colors
    final Color contentColor = AppColors.primaryColor.inverted;

    final double logoSize = isDesktop ? 80 : 56;
    final double verticalSpacing = (screenHeight * .022).clamp(12.0, 24.0);
    final double titleSize = isDesktop ? 32 : 26;
    final double bodyFontSize = 16;
    final double buttonHeight = 44;
    final double buttonSpacing = 8;
    final double rowSpacing = 8;
    final double iconSize = 16;
    final double fontSize = 12;
    final double borderRadius = 16;

    final double buttonsAreaHeight =
        buttonHeight * 2 + rowSpacing + (buttonHeight * 0.15) + 16.0;

    final double contentMaxWidth =
        screenWidth.clamp(0.0, CortexDesign.medium);
    final double horizontalPadding =
        isDesktop ? 0 : (isTablet ? 0 : screenWidth * 0.12);
    final double topPadding = MediaQuery.paddingOf(context).top;

    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxHeight - widget.bottomPadding - topPadding;
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final space = room / scale.clamp(1.0, 2.5);
        return AnimatedBuilder(
          animation: _modeAnimation,
          builder: (context, child) {
            return Padding(
              padding: EdgeInsets.only(bottom: widget.bottomPadding),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: space < 145 ? 0 : 1,
                child: CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: IgnorePointer(
                    ignoring: space < 145,
                    child: Column(
                      children: [
                        const Spacer(),
                        Container(
                          width: contentMaxWidth,
                          padding: EdgeInsets.only(
                              top: topPadding,
                              right: horizontalPadding,
                              left: horizontalPadding),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // --- 1. LOGO AREA (Swapping) ---
                              Center(
                                child: SizedBox(
                                  height: logoSize,
                                  width: logoSize,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      // CORTEX Logo
                                      Opacity(
                                        opacity: (1.0 - _modeAnimation.value)
                                            .clamp(0.0, 1.0),
                                        child: Transform.scale(
                                          scale: 1.0 -
                                              (_modeAnimation.value * 0.2),
                                          child: ScaleTransition(
                                            scale: _breathingScaleAnimation,
                                            child: AnimatedBuilder(
                                              animation: _bounceAnimation,
                                              builder: (context, child) {
                                                return Transform.scale(
                                                  scale: _bounceAnimation.value,
                                                  child: child,
                                                );
                                              },
                                              child: IconButton(
                                                onPressed:
                                                    _modeAnimation.value < 0.5
                                                        ? _handleIconTap
                                                        : null,
                                                iconSize: logoSize,
                                                padding: EdgeInsets.zero,
                                                icon: HomeCortex(
                                                  size: logoSize*.85,
                                                  ink: AppColors.primaryColor.inverted,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),

                                      // FLUX (GHOST) Logo
                                      IgnorePointer(
                                        child: Opacity(
                                          opacity: _modeAnimation.value
                                              .clamp(0.0, 1.0),
                                          child: Transform.scale(
                                            scale: 0.8 +
                                                (_modeAnimation.value * 0.2),
                                            child: ScaleTransition(
                                              scale: _breathingScaleAnimation,
                                              child: SvgPicture.asset(
                                                'assets/icons/on/ghost.svg',
                                                width: CortexDesign.iconSize(
                                                    screenWidth,
                                                    tier: 3),
                                                height: CortexDesign.iconSize(
                                                    screenWidth,
                                                    tier: 3),
                                                fit: BoxFit.contain,
                                                colorFilter: ColorFilter.mode(
                                                    contentColor,
                                                    BlendMode.srcIn),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Fixed gap
                              SizedBox(height: verticalSpacing * 0.5),

                              // --- 2. CONTENT AREA (Sliding & Fading) ---
                              Stack(
                                children: [
                                  // STANDARD CONTENT
                                  IgnorePointer(
                                    ignoring: _modeAnimation.value > 0.1,
                                    child: Opacity(
                                      opacity: (1.0 - _modeAnimation.value * 2)
                                          .clamp(0.0, 1.0),
                                      child: Transform.translate(
                                        offset: Offset(
                                            0, -30.0 * _modeAnimation.value),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            // Title (Standard)
                                            _buildEntranceItem(
                                                startTime: 0.0,
                                                endTime: 0.5,
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    // Title (Standard) —
                                                    // plain fill; the old
                                                    // ShaderMask "shimmer"
                                                    // gradient was removed
                                                    // per final-polish spec.
                                                    Text(
                                                      _getGreetingText(
                                                          context, username),
                                                      style: TextStyle(
                                                        fontSize: titleSize,
                                                        letterSpacing: 0.5,
                                                        color: contentColor,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                    SizedBox(
                                                        height:
                                                            verticalSpacing *
                                                                0.25),
                                                    _GreetingSection(
                                                      visible: space >= 205,
                                                      child: Text(
                                                      _getSubtitleText(context),
                                                      style: TextStyle(
                                                        fontSize:
                                                            titleSize * 0.55,
                                                        color: contentColor
                                                            .withValues(
                                                                alpha: 0.65),
                                                        fontWeight:
                                                            FontWeight.normal,
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                    ),
                                                  ],
                                                )),
                                            SizedBox(
                                                height: verticalSpacing * 0.3),

                                            // Description <-> Buttons (Timed, smooth crossfade, same position)
                                            _GreetingSection(
                                              visible: space >= 355,
                                              child: Container(
                                              constraints: BoxConstraints(
                                                  minHeight: buttonsAreaHeight),
                                              child: AnimatedBuilder(
                                                animation: _swapController,
                                                builder: (context, _) {
                                                  final t =
                                                      _swapController.value;
                                                  final descOpacity =
                                                      (1.0 - t).clamp(0.0, 1.0);
                                                  final btnOpacity =
                                                      t.clamp(0.0, 1.0);

                                                  // Adding smooth sliding transition similar to a cube effect
                                                  final descOffset =
                                                      Offset(0, 30.0 * t);
                                                  final btnOffset = Offset(
                                                      0, -30.0 * (1 - t));

                                                  return Stack(
                                                    alignment:
                                                        Alignment.topCenter,
                                                    children: [
                                                      IgnorePointer(
                                                        ignoring:
                                                            descOpacity < 0.05,
                                                        child: RepaintBoundary(
                                                          child: Transform
                                                              .translate(
                                                            offset: descOffset,
                                                            child: Opacity(
                                                              opacity:
                                                                  descOpacity,
                                                              child:
                                                                  _buildEntranceItem(
                                                                startTime: 0.1,
                                                                endTime: 0.6,
                                                                child: Padding(
                                                                  padding:
                                                                      EdgeInsets
                                                                          .symmetric(
                                                                    horizontal:
                                                                        logoSize *
                                                                            0.1,
                                                                  ),
                                                                  child: Text(
                                                                    l10n.defaultViewDescription,
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          bodyFontSize,
                                                                      color: contentColor.withValues(
                                                                          alpha:
                                                                              0.8),
                                                                      height:
                                                                          1.5,
                                                                    ),
                                                                    textAlign:
                                                                        TextAlign
                                                                            .center,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      IgnorePointer(
                                                        ignoring:
                                                            btnOpacity < 0.05,
                                                        child: RepaintBoundary(
                                                          child: Transform
                                                              .translate(
                                                            offset: btnOffset,
                                                            child: Opacity(
                                                              opacity:
                                                                  btnOpacity,
                                                              child: Padding(
                                                                padding: EdgeInsets
                                                                    .symmetric(
                                                                  horizontal:
                                                                      logoSize *
                                                                          0.1,
                                                                ),
                                                                child:
                                                                    _buildFeatureButtons(
                                                                  context,
                                                                  l10n,
                                                                  buttonHeight:
                                                                      buttonHeight,
                                                                  buttonSpacing:
                                                                      buttonSpacing,
                                                                  rowSpacing:
                                                                      rowSpacing,
                                                                  iconSize:
                                                                      iconSize,
                                                                  fontSize:
                                                                      fontSize,
                                                                  borderRadius:
                                                                      borderRadius,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  );
                                                },
                                              ),
                                            ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // FLUX CONTENT
                                  IgnorePointer(
                                    ignoring: _modeAnimation.value < 0.9,
                                    child: Opacity(
                                      opacity:
                                          ((_modeAnimation.value - 0.5) * 2)
                                              .clamp(0.0, 1.0),
                                      child: Transform.translate(
                                        offset: Offset(
                                            0,
                                            30.0 *
                                                (1.0 - _modeAnimation.value)),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            SizedBox(
                                                height: verticalSpacing * 0.2),
                                            Text(
                                              l10n.fluxChatTitle,
                                              style: TextStyle(
                                                fontSize: titleSize,
                                                letterSpacing: 0.5,
                                                color: contentColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                            SizedBox(
                                                height: verticalSpacing * 0.6),
                                            Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: logoSize * 0.1),
                                              child: Text(
                                                l10n.fluxChatDescription,
                                                style: TextStyle(
                                                  fontSize: bodyFontSize,
                                                  color: contentColor
                                                      .withValues(alpha: 0.8),
                                                  height: 1.5,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                  ),
                ),
              ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _GreetingSection extends StatelessWidget {
  const _GreetingSection({required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      tween: Tween(end: visible ? 1.0 : 0.0),
      child: IgnorePointer(ignoring: !visible, child: child),
      builder: (context, t, child) => ClipRect(
        child: Align(
          heightFactor: t,
          child: Opacity(opacity: t, child: child),
        ),
      ),
    );
  }
}
