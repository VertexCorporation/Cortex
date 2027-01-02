part of '../input.dart';

extension _InputFieldStateLayout on InputFieldState {
  Widget _layoutBuild(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final screen = width.clamp(0.0, CortexDesign.readingWidth);
    final font = screen * (screen >= CortexDesign.medium ? .025 : .04);
    final voice = context.select<InputProvider, bool>((p) => p.isVoiceModeActive);
    if (voice && _enlarged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _featureProvider?.isVoiceModeActive == true) _setEditor(false);
      });
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final multiline = !voice && composerNeedsToolbar(
          value.text,
          width,
          Theme.of(context).textTheme.bodyLarge!.copyWith(fontSize: font),
          Directionality.of(context),
          MediaQuery.textScalerOf(context),
          Localizations.maybeLocaleOf(context),
        );
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: (multiline || _enlarged) ? 1 : 0),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          builder: (context, progress, _) => _buildAt(context, progress),
        );
      },
    );
  }

  Widget _buildAt(BuildContext context, double progress) {
    AppColors.watch(context);
    final viewportWidth = MediaQuery.of(context).size.width;
    final screenWidth = viewportWidth.clamp(0.0, CortexDesign.readingWidth);
    final bool isTablet = screenWidth >= CortexDesign.medium;

    // Watched so provider flips (dictation, feature modes, VOICE MODE and
    // its activation) rebuild this subtree: the row reads the
    // provider directly, but the capsule expansion trigger inside it and
    // the voice morphs below depend on this rebuild.
    final inputProvider = context.watch<InputProvider>();
    final bool isVoiceMode = inputProvider.isVoiceModeActive;
    // Voice activation owns this clock; orb expansion cannot reverse it.
    _syncVoiceMorphAnimation(isVoiceMode);

    final radius = lerpDouble(CortexDesign.cardRadius, 24, progress)!;

    // Keep layout and side-control hit regions mounted as the capsule fades.
    return AnimatedBuilder(
      animation: Listenable.merge([_expandAnimation, _voiceMorphAnimation, _editor]),
      builder: (context, child) {
        final double t = _expandAnimation.value;
        // Voice Mode entry morph progress (0 = normal chat, 1 = voice).
        final double voiceT = _voiceMorphAnimation.value;
        final double normalInset = lerpDouble(
          composerCapsuleInset(viewportWidth, expanded: false),
          composerCapsuleInset(viewportWidth, expanded: true),
          t,
        )!;
        final capsuleInset = normalInset * (1 - progress);
        // The capsule is a painted backdrop: the interactive row beneath
        // it spans the full bar width so the detached "+" and action
        // bubbles stay inside the hit-test bounds of every ancestor.
        // (Painting outside a box is legal with Clip.none, but hit
        // testing is bounds-checked at every level — a control that
        // paints outside its parent simply cannot receive taps.)
        return LayoutBuilder(builder: (context, bounds) {
          // SafeArea and KeyboardInset already consume the lower insets.
          final height = bounds.hasBoundedHeight
              ? bounds.maxHeight : MediaQuery.sizeOf(context).height;
          final top = MediaQuery.paddingOf(context).top + kToolbarHeight + 22;
          final reserve = top.clamp(0.0, (height - 128).clamp(0.0, height));
          final bottom = height < 260 ? 6.0 : 20.0;
          final available = (height - reserve - bottom).clamp(0.0, height);
          return Padding(
            padding: EdgeInsets.only(
              bottom: bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: available),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          CortexDesign.readingInset(viewportWidth) + capsuleInset,
                    ),
                    child: PluginPicker(
                      key: _plugins,
                      controller: widget.controller,
                      focus: widget.textFieldFocusNode,
                      draft: inputProvider.pluginDraft,
                      enabled:
                          (widget.isDynamicChatMode || widget.isServerSideModel) &&
                          !widget.isEditingMode &&
                          !widget.isSending &&
                          !inputProvider.isVoiceRecording &&
                          !isVoiceMode,
                    ),
                  ),
                  Flexible(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Painted capsule border/background, inset exactly where the
                        // old container sat. The ±1 matches the 1px border that used
                        // to wrap this box around the 4px vertical padding.
                        //
                        // Voice Mode entry: the capsule shrinks inward and fades
                        // — the composer keeps its geometry (the compact orb anchors
                        // to the panel's top edge) while its visual dissolves to make
                        // room for the expanded orb stage.
                        Positioned(
                          left:
                              CortexDesign.readingInset(viewportWidth) + capsuleInset,
                          right:
                              CortexDesign.readingInset(viewportWidth) + capsuleInset,
                          top: -1.0,
                          bottom: -1.0,
                          child: Transform(
                            transform: Matrix4.translationValues(0, -18 * voiceT, 0),
                            child: Transform.scale(
                              scaleX: 1.0 - 0.80 * voiceT,
                              scaleY: 1.0 - 0.45 * voiceT,
                              child: Opacity(
                                opacity: 1.0 - voiceT,
                                child: GlassClip(
                                  enabled:voiceT==0, radius: BorderRadius.circular(radius),
                                  child: DecoratedBox(
                                    key: const ValueKey('composer_capsule'),
                                    decoration: BoxDecoration(
                                      color: CortexGlass.fill,
                                      borderRadius: BorderRadius.circular(radius),
                                      border: Border.all(
                                        color: CortexGlass.line,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Interactive content. Attachments and the RAG chip are
                        // pinned to the capsule interior; the composer row below
                        // is deliberately full bar width so its detached bubbles
                        // remain inside the hit-test region.
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      CortexDesign.readingInset(viewportWidth) +
                                      capsuleInset +
                                      1.0,
                                ),
                                // Attachments and the RAG chip dissolve with the
                                // capsule in the fullscreen voice stage.
                                child: Opacity(
                                  opacity: 1.0 - voiceT,
                                  child: IgnorePointer(
                                    ignoring: voiceT > 0.05,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: (available - 112).clamp(0.0, available),
                                      ),
                                      child: SingleChildScrollView(
                                        primary: false,
                                        child: child!,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // The composer row is the only mode now. Dictation
                              // keeps the row and the capsule expansion, dims the
                              // "+" for the duration, turns the action button into
                              // Stop, and overlays the field itself with the live
                              // waveform (see [_DictationWave]) — the transcript
                              // reappears once the session ends.
                              Flexible(
                                child: _buildExpandingComposerRow(
                                  context,
                                  screenWidth,
                                  isTablet,
                                  isSendButtonEnabled,
                                  isActionPermitted,
                                  0.0,
                                  capsuleInset,
                                  toolbar: progress,
                                  isVoiceMode: isVoiceMode,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
      // Attachments and the RAG chip stay off the animation's rebuild
      // path; the composer row is built inside the builder because it
      // needs the animated capsule inset to re-anchor its geometry.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AttachmentPreviewSection(
            screenWidth: screenWidth,
            isTablet: isTablet,
          ),

          _RagStatusChip(screenWidth: screenWidth),
          SkillChip(
            model: context.watch<ChatSessionProvider>().selectedModel,
          ),
        ],
      ),
    );
  }
}

// Always measure the focused single-row geometry. Measuring the animated
// width would make a three-line draft oscillate as soon as it reflows.
bool composerNeedsToolbar(String text, double width, TextStyle style,
    TextDirection direction, TextScaler scaler, Locale? locale) {
  if (text.isEmpty) return false;
  final screen = width.clamp(0.0, CortexDesign.readingWidth);
  final inset = CortexDesign.readingInset(width) +
      composerCapsuleInset(width, expanded: true) + 1;
  final available = width - 2 * inset - InputFieldState.inputEdgeGap -
      InputFieldState.edgeGap - InputFieldState.buttonSizeFor(screen) -
      InputFieldState.inputGap - 12 - style.fontSize! * .04 - 1;
  final probe = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    locale: locale,
    maxLines: 2,
  )..layout(maxWidth: available < 1 ? 1 : available);
  final overflow = probe.didExceedMaxLines;
  probe.dispose();
  return overflow;
}
