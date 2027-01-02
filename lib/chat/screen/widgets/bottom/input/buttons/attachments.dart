part of '../buttons.dart';

// -----------------------------------------------------------------------------
// CANONICAL "+" FEATURE STATE
// -----------------------------------------------------------------------------
/// The canonical state of "the `+` bubble currently represents an actively
/// selected feature, toggle or model-implied mode".
///
/// This ONE definition is the source of truth for BOTH:
///  * the bubble's ACTIVE VISUALS (inverted border/background — the paint
///    merely reflects this state, never the reverse), and
///  * the composer capsule's EXPANSION: an active feature is meaningful input
///    state, so the capsule must stay open even when the keyboard is closed,
///    the field is unfocused, dictation is idle and the text is empty. The
///    active `+` must never collapse out from under the user.
///
/// The capsule may collapse only when this state AND every other activity
/// signal (focus, text, dictation) are all absent. Never branch on the
/// painted colors — branch on this state.
bool composerFeatureActive(
  InputProvider inputProvider,
  ModelEntity? currentModel,
) =>
    inputProvider.featureMode != ChatInputMode.none ||
    inputProvider.enableWebSearch ||
    inputProvider.ragEnabled ||
    (inputProvider.skill != null &&
        skillsFit(inputProvider.featureMode, currentModel)) ||
    currentModel?.type == 'offline' ||
    currentModel?.outputs['image'] == true ||
    currentModel?.outputs['audio'] == true ||
    currentModel?.outputs['video'] == true ||
    currentModel?.category == 'image' ||
    currentModel?.category == 'audio' ||
    currentModel?.category == 'video';

// -----------------------------------------------------------------------------
// 2. ADD ATTACHMENT BUTTON (Refactored for Multi-file Support)
// -----------------------------------------------------------------------------
class AddPhotoButton extends StatefulWidget {
  final VoidCallback? onPlugins;
  final bool isLimitExceeded;
  final bool isPhotoLoading;
  final AppLocalizations localizations;
  final TextEditingController controller;
  final bool hasSelectedFeature;
  final double bubbleProgress;
  final double detachedFraction;
  final double bubbleScale;

  /// Inactive state used while dictation is running: the bubble stays
  /// visible but fades out and refuses taps so the speech session cannot
  /// be interrupted from here — Stop on the action slot is the only exit.
  final bool isDimmed;

  const AddPhotoButton({
    this.onPlugins,
    super.key,
    required this.isLimitExceeded,
    required this.isPhotoLoading,
    required this.localizations,
    required this.controller,
    this.hasSelectedFeature = false,
    this.bubbleProgress = 1.0,
    this.detachedFraction = 1.0,
    this.bubbleScale = 1.0,
    this.isDimmed = false,
  });

  @override
  State<AddPhotoButton> createState() => _AddPhotoButtonState();
}

class _AddPhotoButtonState extends State<AddPhotoButton> {
  bool _isOpened = false;

  @override
  Widget build(BuildContext context) {
    PreferenceScope.watch(context);
    final inputProvider = context.watch<InputProvider>();
    final screenWidth = MediaQuery.sizeOf(context).width;

    // Voice entry owns Flow/X; orb expansion only changes presentation.
    final bool flowStage = inputProvider.isVoiceModeActive;
    final voiceService = context.watch<VoiceService>();
    final bool flowOn =
        flowStage && (voiceService.isFlowMode || voiceService.isFlowActive);

    final sessionProvider = context.watch<ChatSessionProvider>();
    final currentModel = sessionProvider.selectedModel;

    // ONE canonical definition (see [composerFeatureActive]) drives both the
    // bubble's active visuals here and the composer capsule's expansion in
    // the input row — an active feature can never paint itself active and
    // then have the capsule collapse the control away.
    final bool isFeatureActive =
        widget.hasSelectedFeature ||
        composerFeatureActive(inputProvider, currentModel);

    final double progress = flowStage
        ? 1.0
        : widget.bubbleProgress.clamp(0.0, 1.0);
    final bool visualActive = flowStage ? flowOn : isFeatureActive;
    // Inside the capsule the glass is already painted behind the button.
    // Fade in its own matching surface only as it leaves the capsule.
    final useGlass = !flowStage && !visualActive;
    final rawBackgroundColor = useGlass
        ? CortexGlass.fill
        : (visualActive ? AppColors.action : CortexGlass.panel);
    final fillProgress = useGlass ? progress * widget.detachedFraction : progress;
    final Color backgroundColor = rawBackgroundColor.withValues(
      alpha: rawBackgroundColor.a * fillProgress,
    );
    final Color rawBorderColor = visualActive
        ? AppColors.action
        : AppColors.border;
    final Color borderColor = rawBorderColor.withValues(
      alpha: rawBorderColor.a * progress,
    );
    final Color iconColor = visualActive
        ? AppColors.primaryColor
        : AppColors.primaryColor.inverted;

    final bool isMaxAttachments = inputProvider.attachments.length >= 9;
    final bool buttonDisabled =
        widget.isLimitExceeded ||
        (widget.isPhotoLoading && isMaxAttachments) ||
        widget.isDimmed;
    // The whole bubble grows with the capsule expansion (bubbleScale); the
    // "+" glyph and padding are size-relative, so they scale along.
    final double size =
        (screenWidth * 0.086).clamp(32.0, 38.0) * widget.bubbleScale;

    final Widget bubble = GestureDetector(
      onTap: !flowStage && (buttonDisabled || widget.isPhotoLoading)
          ? () {
              CortexHaptics.heavyImpact();
            }
          : flowStage
          ? () async {
              CortexHaptics.lightImpact();
              final user = context.read<UserProvider?>();
              if (!flowOn && voiceAllowanceExhausted(voiceService, user)) {
                // Tier-correct routing (Free → Plus, Plus → Pro, Pro →
                // Ultra; Ultra opens nothing — see voice.dart).
                openVoiceUpgrade(
                  tier:
                      user?.subscription.effectiveTier ?? SubscriptionTier.free,
                );
                return;
              }
              voiceService.toggleFlowMode();
              final conversation = context.read<ConversationProvider>();
              if (voiceService.isFlowMode &&
                  conversation.messages.any(
                    (message) =>
                        message.isUserMessage && message.text.trim().isNotEmpty,
                  )) {
                voiceService.startFlow();
              }
            }
          : () async {
              CortexHaptics.lightImpact();
              if (mounted) setState(() => _isOpened = true);
              await showFeaturesSheet(
                onPlugins: widget.onPlugins,
                context: context,
                controller: widget.controller,
              );
              if (mounted) setState(() => _isOpened = false);
            },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border.all(
            color: borderColor,
            // The Flow button's frame must READ on the voice stage: the
            // same 2px weight the active-feature bubble uses, so the orb's
            // left control never dissolves into the background.
            width: (isFeatureActive || flowStage) ? 2 : 1,
          ),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: AnimatedRotation(
            turns: _isOpened ? 1.375 : 0.0,
            duration: CortexMotion.of(context, CortexMotion.rotation),
            curve: Curves.easeInOutCubic,
            child: AnimatedSwitcher(
              duration: CortexMotion.of(context, CortexMotion.crossFade),
              switchInCurve: Curves.easeOutQuad,
              switchOutCurve: Curves.easeInQuad,
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: flowStage
                  ? SvgPicture.asset(
                      'assets/icons/flow.svg',
                      key: const ValueKey('flow_icon'),
                      width: size * 0.62,
                      height: size * 0.62,
                      colorFilter: ColorFilter.mode(
                        flowOn
                            ? AppColors.primaryColor
                            : AppColors.primaryColor.inverted,
                        BlendMode.srcIn,
                      ),
                    )
                  : TweenAnimationBuilder<Color?>(
                      key: const ValueKey('plus_icon'),
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      tween: ColorTween(end: iconColor),
                      builder: (context, color, child) {
                        return SvgPicture.asset(
                          'assets/icons/plus.svg',
                          // The "+" glyph fills more of its circle so the
                          // hollow bubble reads the same size as the filled
                          // action button.
                          width: size * 0.75,
                          height: size * 0.75,
                          colorFilter: ColorFilter.mode(
                            color ?? iconColor,
                            BlendMode.srcIn,
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
    // One stable root for both states: swapping Opacity in and out on the
    // dictation toggle would destroy and rebuild the whole bubble subtree
    // (its semantics included) twice per session. Keeping the shape
    // constant and animating only the opacity value leaves the element and
    // semantics trees untouched while dimming exactly as before.
    return Opacity(
      opacity: widget.isDimmed && !flowStage ? 0.4 : 1.0,
      child: GlassClip(
        enabled: useGlass && fillProgress > 0,
        radius: BorderRadius.circular(size / 2),
        child: bubble,
      ),
    );
  }
}

// FeaturesButton removed as it's merged into AddPhotoButton
// -----------------------------------------------------------------------------
// 4. MODEL SELECT BUTTON
// -----------------------------------------------------------------------------
class ModelSelectButton extends StatelessWidget {
  final double screenWidth;
  final bool isTablet;
  final AppLocalizations localizations;
  final VoidCallback? onSelectionComplete;

  const ModelSelectButton({
    super.key,
    required this.screenWidth,
    required this.isTablet,
    required this.localizations,
    this.onSelectionComplete,
  });

  @override
  Widget build(BuildContext context) {
    final sessionProvider = context.watch<ChatSessionProvider>();
    final bool isDynamic = sessionProvider.isDynamicChat;
    final String displayText = isDynamic
        ? localizations.dynamicChatTitle
        : (sessionProvider.modelTitle ?? localizations.modelLabel);
    final double borderRadius = 30.0;
    final double fontSize = isTablet ? screenWidth * 0.02 : 13.0;

    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Material(
          color: CortexGlass.panel,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: AppColors.border, width: 1.0),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(borderRadius),
              onTap: () {
                CortexHaptics.lightImpact();

                // Eagerly read from context before opening the sheet (and before it closes)
                final modelService = context.read<ModelService>();
                final selectionService = context.read<SelectionService>();
                final inputProvider = context.read<InputProvider>();
                final langCode = Localizations.localeOf(context).languageCode;

                showModelSelectionSheet(
                  context: context,
                  localizations: localizations,
                  currentModelId: sessionProvider.modelId ?? '',
                  initialModels: sessionProvider.allModels,
                  onModelSelected: (String id) {
                    // 2. Fetch Model Data
                    final model = modelService.getPreciseModelData(
                      id,
                      langCode: langCode,
                    );

                    // 3. Select the Model
                    selectionService.switchActiveModel(model);

                    // Keep input features coherent with selected model capability.
                    if (model.type == 'offline') {
                      inputProvider.clearWebSearch();
                      inputProvider.setFeatureMode(ChatInputMode.offline);
                    } else if (model.outputs['image'] == true ||
                        model.outputs['audio'] == true) {
                      inputProvider.clearFeatureMode();
                      inputProvider.clearWebSearch();
                    } else if (inputProvider.featureMode ==
                        ChatInputMode.offline) {
                      inputProvider.clearFeatureMode();
                    }
                  },
                ).then((didSelect) {
                  if (didSelect != true) return;
                  Future.delayed(const Duration(milliseconds: 120), () {
                    onSelectionComplete?.call();
                  });
                });
              },
              child: Container(
                constraints: BoxConstraints(maxWidth: screenWidth * 0.55),
                padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 16.0 : 14.0,
                  vertical: 8.0,
                ),
                child: AnimatedSize(
                  duration: CortexMotion.of(context, CortexMotion.expansion),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: CortexMotion.of(context, CortexMotion.crossFade),
                          transitionBuilder:
                              (Widget child, Animation<double> animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: child,
                                );
                              },
                          child: OverflowText(
                            text: displayText,
                            key: ValueKey<String>(displayText),
                            maxLines: 1,
                            style: TextStyle(
                              color: AppColors.primaryColor.inverted,
                              fontSize: fontSize,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Transform.rotate(
                        angle: -1.5708,
                        child: VertexIcon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.primaryColor.inverted,
                          size: CortexDesign.icon * .75,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (isDynamic)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(borderRadius),
                  gradient: LinearGradient(
                    colors: [
                      AppColors.senaryColor.withValues(alpha: 0.1),
                      Colors.transparent,
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
