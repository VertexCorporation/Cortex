part of '../input.dart';

extension _InputFieldStateLayout on InputFieldState {
  Widget _layoutBuild(BuildContext context) {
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

    final double radius = CortexDesign.cardRadius;

    // Keep layout and side-control hit regions mounted as the capsule fades.
    return AnimatedBuilder(
      animation: Listenable.merge([_expandAnimation, _voiceMorphAnimation]),
      builder: (context, child) {
        final double t = _expandAnimation.value;
        // Voice Mode entry morph progress (0 = normal chat, 1 = voice).
        final double voiceT = _voiceMorphAnimation.value;
        // The collapsed pill is drawn at the share composerCapsuleInset()
        // computes (85% of the old share, floored on narrow phones); the
        // expanded share is untouched, so the morph visibly grows the
        // capsule itself. The helper is shared with the edit-mode banner,
        // which hugs the pill exactly.
        final double capsuleInset = lerpDouble(
          composerCapsuleInset(viewportWidth, expanded: false),
          composerCapsuleInset(viewportWidth, expanded: true),
          t,
        )!;
        // The capsule is a painted backdrop: the interactive row beneath
        // it spans the full bar width so the detached "+" and action
        // bubbles stay inside the hit-test bounds of every ancestor.
        // (Painting outside a box is legal with Clip.none, but hit
        // testing is bounds-checked at every level — a control that
        // paints outside its parent simply cannot receive taps.)
        return Padding(
          padding: const EdgeInsets.only(
            bottom: 12.0, // Daha az margin (1-2 cm aşağı çekilmiş hali)
          ),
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
              Stack(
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
                              child: child!,
                            ),
                          ),
                        ),
                        // The composer row is the only mode now. Dictation
                        // keeps the row and the capsule expansion, dims the
                        // "+" for the duration, turns the action button into
                        // Stop, and overlays the field itself with the live
                        // waveform (see [_DictationWave]) — the transcript
                        // reappears once the session ends.
                        _buildExpandingComposerRow(
                          context,
                          screenWidth,
                          isTablet,
                          isSendButtonEnabled,
                          isActionPermitted,
                          0.0,
                          capsuleInset,
                          isVoiceMode: isVoiceMode,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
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
        ],
      ),
    );
  }
}
