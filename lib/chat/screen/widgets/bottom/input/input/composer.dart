part of '../input.dart';

extension _InputFieldStateComposer on InputFieldState {
  Widget _buildExpandingComposerRow(
    BuildContext context,
    double screenWidth,
    bool isTablet,
    bool isSendButtonEnabled,
    bool isActionPermitted,
    // Pinned to 0 since the waveform swap was retired: a non-null value
    // keeps the microphone visible while dictation runs, and the mic dims
    // and ignores taps for the duration.
    double recordingProgress,
    // Animated inset between the bar edge and the capsule border. The row
    // is wider than the capsule, so it re-anchors every interior-relative
    // control back to the capsule with this.
    double capsuleInset, {
    // Voice Mode V2: locks the text field (the voice session owns the
    // input path) and drives the fullscreen outward control shift.
    required bool isVoiceMode,
    required double toolbar,
  }) {
    final inputProvider = context.read<InputProvider>();
    // Dictation expands the capsule as well, so the speech transcript
    // lands in the roomy field instead of the compact pill.
    final bool isDictating = inputProvider.isVoiceRecording;
    // So does content sitting in the field: words must never be dropped
    // back into the compact pill — not even once the field loses focus.
    // (initState listens to the controller and rebuilds exactly when the
    // empty↔non-empty flip happens, so the capsule animates once here,
    // not on every keystroke.)
    final bool hasText = widget.controller.text.trim().isNotEmpty;
    // The CANONICAL "+" active-feature state (see [composerFeatureActive] in
    // buttons.dart) — the same state that turns the bubble's border/background
    // inverted. An active feature selection (a `+` feature, web search, RAG,
    // or a model-implied mode like offline/image/video/audio) is meaningful
    // input state: the capsule stays open with the keyboard closed, the field
    // unfocused and empty, and no dictation, so the active `+` control can
    // never be collapsed away. Collapse is legal only when it AND every other
    // activity signal are all absent.
    final bool hasActiveFeature = composerFeatureActive(
      inputProvider,
      context.read<ChatSessionProvider>().selectedModel,
    );
    final bool isComposerExpanded =
        widget.textFieldFocusNode.hasFocus ||
        isDictating ||
        hasText ||
        hasActiveFeature;
    final bool hasSelectedFeature = hasActiveFeature;

    if (!isVoiceMode && _voiceMorphController.isDismissed) {
      _syncExpandAnimation(isComposerExpanded);
    } else {
      _expandController.stop();
    }

    // Shared composer geometry. The capsule is compact while collapsed (all
    // controls inside) and opens slightly once expanded, at which point the
    // detachable "+" and action bubbles float outside its border while the
    // microphone stays anchored inside.
    final double buttonSize = InputFieldState.buttonSizeFor(screenWidth);

    return LayoutBuilder(
      builder: (context, constraints) {
        // The row spans the FULL bar width (the capsule is only a painted
        // backdrop behind it), so the detached bubbles stay inside the
        // hit-test bounds of the row and of every ancestor above it.
        //
        // Offset from the row edge to the capsule interior — reading inset
        // + animated capsule inset + the 1px capsule border — which is
        // also the horizontal room between the capsule border and the
        // screen edge, per side. Every interior-relative control below is
        // re-anchored to the capsule border with it.
        final double base =
            CortexDesign.readingInset(MediaQuery.sizeOf(context).width) +
            capsuleInset +
            1.0;
        final double outerMargin = base;

        return AnimatedBuilder(
          animation: Listenable.merge([_expandAnimation, _voiceMorphAnimation]),
          builder: (context, child) {
            final double t = _expandAnimation.value;
            // Voice Mode entry morph progress (0 = normal chat, 1 = voice).
            final double voiceT = _voiceMorphAnimation.value;

            // The detachable bubbles swell slowly along with the expansion.
            final double normalScale = lerpDouble(1.0, InputFieldState.expandedButtonGrow, t)!;
            final double buttonScale = lerpDouble(
              normalScale * (1 - .14 * toolbar),
              InputFieldState.expandedButtonGrow * 1.08,
              voiceT,
            )!;
            final double grownButtonSize = buttonSize * normalScale;

            // Detached bubbles ride in the margin between the capsule border
            // and the screen edge, offset so the screen-side gap is ~3x the
            // capsule-side gap (0.25 / 0.75 of the free space). The clamp
            // keeps them inside the screen on narrow viewports.
            final double freeSpace = outerMargin - 1 - grownButtonSize;
            final double screenSideGap = freeSpace * InputFieldState.detachedScreenShare;
            final double detach =
                outerMargin -
                (screenSideGap > InputFieldState.screenEdgeGap ? screenSideGap : InputFieldState.screenEdgeGap);

            // Reuse the normal composer's detached control destination.
            // Voice entry owns this movement independently of orb expansion.
            final double controlOffset = lerpDouble(
              lerpDouble(InputFieldState.edgeGap, -detach, t)!,
              -detach,
              voiceT,
            )!;
            // Grow around each existing center, with no extra translation.
            final growthInset = buttonSize * (buttonScale - normalScale) / 2;
            final double plusLeft = controlOffset - growthInset;
            // The microphone never detaches; it slides to the interior right
            // edge once the action button vacates its collapsed slot.
            final double micRight = lerpDouble(
              InputFieldState.edgeGap + buttonSize + InputFieldState.buttonGap,
              InputFieldState.edgeGap,
              t,
            )!;

            // The text field fills the space left between the controls; the
            // compact capsule itself provides the small overall footprint.
            final double inputLeft = lerpDouble(
              // The field already contributes 2 outer + 4 content pixels.
              InputFieldState.edgeGap + buttonSize + InputFieldState.buttonGap - 6,
              InputFieldState.inputEdgeGap,
              t,
            )!;
            final double inputRight = lerpDouble(
              InputFieldState.edgeGap + buttonSize * 2 + InputFieldState.buttonGap + InputFieldState.inputGap,
              InputFieldState.edgeGap + buttonSize + InputFieldState.inputGap,
              t,
            )!;

            final dock = Alignment(0, toolbar);
            final slot = (grownButtonSize + 4).clamp(48.0, 54.0);
            final insetY = toolbar * (slot - buttonSize * buttonScale) / 2;
            final bottomInset = toolbar * slot;
            final edge = lerpDouble(plusLeft, 6, toolbar)!;
            final microphone = lerpDouble(micRight, 10 + grownButtonSize, toolbar)!;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: base + lerpDouble(inputLeft, 10, toolbar)!,
                    right: base + lerpDouble(inputRight, 10, toolbar)!,
                    bottom: bottomInset,
                  ),
                  // The text field dissolves with the capsule in the
                  // fullscreen voice stage (the orb owns the interaction),
                  // and in compact voice mode it is read-only: the voice
                  // session owns the input path and the keyboard may never
                  // reopen over it.
                  child: AnimatedSize(
                    alignment: Alignment.bottomCenter,
                    duration: _enlarged || _editor.value > 0
                        ? Duration.zero : const Duration(milliseconds: 150),
                    curve: Curves.easeOutCubic,
                    child: Opacity(
                      opacity: 1.0 - voiceT,
                      child: IgnorePointer(
                        ignoring: isVoiceMode,
                        child: Stack(
                          children: [
                            _TextFieldSection(
                              expansion: _editor.value,
                              scroll: _textScroll,
                              key: const ValueKey('textfield'),
                              controller: widget.controller,
                              focusNode: widget.textFieldFocusNode,
                              localizations: widget.localizations,
                              screenWidth: screenWidth,
                              isTablet: isTablet,
                              showHintText: true,
                              isComposerExpanded: isComposerExpanded,
                              progress: t,
                              isDictating: isDictating,
                              isVoiceLocked: isVoiceMode,
                              onEnterPressed: () {
                                if (isSendButtonEnabled) {
                                  widget.onSend();
                                }
                              },
                            ),
                            // While dictation runs the field is covered by the
                            // animated waveform — the takeover the retired
                            // recording layout used to perform, now confined to
                            // the field slot so the capsule, the dimmed "+" and
                            // Stop all stay where they were. The switcher gives
                            // the sheet its fade in/out; the wave itself
                            // undulates with the detected sound level.
                            Positioned.fill(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                switchInCurve: Curves.easeOutQuad,
                                switchOutCurve: Curves.easeInQuad,
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                child: isDictating
                                    ? const _DictationWave(
                                        key: ValueKey('dictation_wave'),
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey('dictation_idle'),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: base + edge,
                  top: 0,
                  bottom: insetY,
                  child: Align(
                    alignment: dock,
                    child: AddPhotoButton(
                      onPlugins:
                          (widget.isDynamicChatMode ||
                                  widget.isServerSideModel) &&
                              !widget.isEditingMode &&
                              !widget.isSending &&
                              !isVoiceMode
                          ? () => _plugins.currentState?.browse()
                          : null,
                      isLimitExceeded: widget.isLimitExceeded,
                      isPhotoLoading: widget.isPhotoLoading,
                      localizations: widget.localizations,
                      controller: widget.controller,
                      hasSelectedFeature: hasSelectedFeature,
                      isDimmed: isDictating,
                      bubbleProgress: t,
                      bubbleScale: buttonScale,
                    ),
                  ),
                ),
                if (toolbar > 0 && !isDictating && !isVoiceMode)
                  Positioned(
                    left: base + edge + buttonSize * buttonScale + 3,
                    bottom: 0,
                    child: IgnorePointer(
                      ignoring: toolbar < .95,
                      child: Opacity(
                        opacity: const Interval(.6, 1).transform(toolbar),
                        child: IconButton(
                          key: const ValueKey('draft_resize'),
                          tooltip: _enlarged
                              ? widget.localizations.closeButton
                              : widget.localizations.edit,
                          onPressed: () => _setEditor(!_enlarged),
                          icon: SizedBox.square(
                            dimension: 20,
                            child: Stack(
                              children: [
                                for (final shrink in [false, true])
                                  Opacity(
                                    opacity: shrink ? _editor.value : 1 - _editor.value,
                                    child: SvgPicture.asset(
                                      shrink ? 'assets/icons/shrink.svg' : 'assets/icons/expand.svg',
                                      width: 20,
                                      height: 20,
                                      colorFilter: ColorFilter.mode(
                                        AppColors.primaryColor.inverted, BlendMode.srcIn,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: base + microphone,
                  top: 0,
                  bottom: insetY,
                  child: Align(
                    alignment: dock,
                    child: MicButton(
                      controller: widget.controller,
                      isSending: widget.isSending,
                      recordingProgress: recordingProgress,
                    ),
                  ),
                ),
                Positioned(
                  right: base + edge,
                  top: 0,
                  bottom: insetY,
                  child: Align(
                    alignment: dock,
                    child: _SendButtonSection(
                      screenWidth: screenWidth,
                      isTablet: isTablet,
                      widget: widget,
                      recordingProgress: recordingProgress,
                      isEnabled: isSendButtonEnabled,
                      isActionPermitted: isActionPermitted,
                      controller: widget.controller,
                      bubbleScale: buttonScale,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
