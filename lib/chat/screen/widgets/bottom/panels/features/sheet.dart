import 'package:cortex/glass.dart';
// lib/chat/screen/widgets/bottom/panels/features/sheet.dart

import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/select.dart';
import 'package:cortex/chat/services/generation.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/funds/funds.dart';
import '../../../offline_setup.dart';

import '../../../../../providers/input.dart';
import '../selection/sheet.dart';
import 'button.dart';
import '../../../../../../fog.dart';
import 'package:cortex/sheet.dart';

import 'package:image_picker/image_picker.dart';
import 'package:camera/camera.dart';
import '../../input/service.dart';

Future<void> showFeaturesSheet({
  VoidCallback? onPlugins,
  required BuildContext context,
  required TextEditingController controller,
}) async {
  FocusScope.of(context).unfocus();

  final browse = await showCortexSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width,
    ),
    builder: (BuildContext modalContext) {
      return ScaledBottomSheet(
        child: _FeaturesSheetContent(
          canBrowsePlugins: onPlugins != null,
          controller: controller,
          parentContext: context,
        ),
      );
    },
  );
  if (browse == true && context.mounted) onPlugins?.call();
}

class _FeaturesSheetContent extends StatefulWidget {
  final TextEditingController controller;
  final BuildContext parentContext;
  final bool canBrowsePlugins;

  const _FeaturesSheetContent({
    required this.controller,
    required this.parentContext,
    required this.canBrowsePlugins,
  });

  @override
  State<_FeaturesSheetContent> createState() => _FeaturesSheetContentState();
}

class _FeaturesSheetContentState extends State<_FeaturesSheetContent> {
  final ScrollController _scrollController = ScrollController();

  /// Camera availability is probed ONCE per sheet presentation. Creating the
  /// future inline in build() re-probes the camera subsystem on every
  /// rebuild (locale change, provider updates), which can flip the
  /// attachments row back to the shimmer state mid-interaction.
  late final Future<List<CameraDescription>> _camerasFuture =
      availableCameras();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    const double topRadius = 28;
    final double contentHorizontalPadding = screenWidth < 360 ? 12 : 18;
    const double itemGap = 7;
    final l10n = AppLocalizations.of(context)!;
    final inputService = InputService();
    final userProvider = context.watch<UserProvider>();
    final sessionProvider = context.watch<ChatSessionProvider>();
    final inputProvider = context.watch<InputProvider>();
    // Credit band for media-generation gating. Media is refused server-side
    // while credits are negative (low_only) and nothing is sendable at or
    // below the floor (blocked), mirroring evaluateCreditPolicy: only the
    // full band offers the credit-costing generation entries. Watching the
    // manager rebuilds the sheet when the band flips, so a refill re-enables
    // the entries without re-presenting the sheet.
    final creditsManager = context.watch<CreditsManager>();
    final bool mediaAvailable =
        creditsManager.accessNotifier.value == CreditAccess.full;
    final subscription = userProvider.subscription;
    final isUltra = subscription.isActive &&
        (subscription.tier == SubscriptionTier.ultra ||
            subscription.mode == SubscriptionMode.lifetime);
    final currentMode = inputProvider.featureMode;
    final currentModel = sessionProvider.selectedModel;
    final bool isOfflineModelSelected = currentModel?.isServerSide == false;
    return Container(
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.82,
      ),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 22),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: CortexGlass.ink.withValues(alpha: .32),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),

          // Features List Wrapped with Fog!
          Flexible(
            child: ScrollFog(
              scrollController: _scrollController,
              topFogHeight: 20,
              bottomFogHeight: 40,
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const ClampingScrollPhysics(),
                // Removed BouncingScrollPhysics
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).padding.bottom + 16.0),
                child: Column(
                  children: [
                    // --- ATTACHMENTS SECTION (File, Camera, Gallery) ---
                    FutureBuilder<List<CameraDescription>>(
                      future: _camerasFuture,
                      builder: (futureContext, snapshot) {
                        // Show the Camera action on mobile even when the
                        // camera probe fails or is still inconclusive: the
                        // picker surfaces the real device state when tapped.
                        // Previously a failed/empty availableCameras() probe
                        // silently removed Camera from the sheet — the
                        // reported "Camera exists in code but is not visible
                        // in the actual + sheet" bug. Only a successful empty
                        // probe (web/desktop) hides the entry.
                        final bool hasCamera = kIsWeb
                            ? (snapshot.hasData &&
                                snapshot.data!.isNotEmpty)
                            : !snapshot.hasData ||
                                snapshot.data!.isNotEmpty;
                        final bool canHandleImages =
                            sessionProvider.isDynamicChat
                                ? true
                                : sessionProvider.canHandleImage;
                        final bool canHandleVideo =
                            sessionProvider.isDynamicChat
                                ? true
                                : sessionProvider.canHandleVideo;
                        final bool canHandleAudio =
                            sessionProvider.isDynamicChat
                                ? true
                                : sessionProvider.canHandleAudio;

                        return Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: contentHorizontalPadding),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. File — always available
                              Expanded(
                                child: FeaturesSheetButton(
                                  layout: FeatureLayout.attachment,
                                  iconPath: 'assets/icons/attachment.svg',
                                  title: l10n.actionFile,
                                  onTap: () {
                                    Navigator.pop(context);
                                    inputService.pickFile(
                                      widget.parentContext,
                                      canHandleAudio: canHandleAudio,
                                      canHandleVideo: canHandleVideo,
                                    );
                                  },
                                ),
                              ),
                              // 2. Camera (Conditional) — sits between File
                              //    and Gallery, wired to the same normal
                              //    attachment pipeline as the Gallery picker.
                              if (hasCamera &&
                                  (canHandleImages || canHandleVideo)) ...[
                                SizedBox(width: itemGap),
                                Expanded(
                                  child: FeaturesSheetButton(
                                    layout: FeatureLayout.attachment,
                                    iconPath: 'assets/icons/camera.svg',
                                    title: l10n.actionCamera,
                                    onTap: () {
                                      Navigator.pop(context);
                                      inputService.pickMediaAction(
                                        widget.parentContext,
                                        source: ImageSource.camera,
                                        supportImage: canHandleImages,
                                        supportVideo: canHandleVideo,
                                        onSelectionComplete: () {},
                                      );
                                    },
                                  ),
                                ),
                              ],
                              // 3. Gallery (Conditional)
                              if (canHandleImages || canHandleVideo) ...[
                                SizedBox(width: itemGap),
                                Expanded(
                                  child: FeaturesSheetButton(
                                    layout: FeatureLayout.attachment,
                                    iconPath: 'assets/icons/gallery.svg',
                                    title: l10n.actionGallery,
                                    onTap: () {
                                      Navigator.pop(context);
                                      inputService.pickMediaAction(
                                        widget.parentContext,
                                        source: ImageSource.gallery,
                                        supportImage: canHandleImages,
                                        supportVideo: canHandleVideo,
                                        onSelectionComplete: () {},
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: contentHorizontalPadding),
                      child: FeatureMediaRow(
                        isSelected: (type) => currentMode == generationModeForTarget(type),
                        canGenerate: creditsManager.canGenerate,
                        isUltra: isUltra,
                        onPick: (type, costKey) {
                          Navigator.pop(context);
                          if (type == 'video' && !isUltra) {
                            navigateToScreen(
                              const FundsScreen(initialPlanType: 'ultra'),
                              direction: const Offset(1, 0),
                            );
                          } else if (!mediaAvailable || !creditsManager.canGenerate(costKey)) {
                            navigateToScreen(const FundsScreen(), direction: const Offset(1, 0));
                          } else {
                            setGenerationFeatureMode(widget.parentContext, targetType: type);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: contentHorizontalPadding),
                      child: Column(children: [
                        if (widget.canBrowsePlugins && !isOfflineModelSelected)
                          FeaturesSheetButton(
                            iconPath: 'assets/icons/mention.svg',
                            title: l10n.pluginsTitle,
                            description: l10n.pluginsUse,
                            onTap: () => Navigator.pop(context, true),
                          ),
                        // 1. USE OFFLINE
                        FeaturesSheetButton(
                          iconPath: 'assets/icons/context.svg',
                          title: l10n.useOffline,
                          description: l10n.useOfflineDescription,
                          isSelected: currentMode == ChatInputMode.offline ||
                              isOfflineModelSelected,
                          onTap: () {
                            if (currentMode == ChatInputMode.offline ||
                                isOfflineModelSelected) {
                              _selectDynamicModel(context);
                            } else {
                              Navigator.pop(context);
                              showOfflineSetup(widget.parentContext);
                              return;
                            }
                            Navigator.pop(context);
                          },
                        ),

                        // 2. DEEP featureReasoning
                        FeaturesSheetButton(
                          iconPath: 'assets/icons/intelligence.svg',
                          title: l10n.featureReasoning,
                          description: l10n.featureReasoningDescription,
                          isSelected: currentMode == ChatInputMode.featureReasoning,
                          onTap: () {
                            _prepareForTextFeature(context);
                            Navigator.pop(context);
                            _handleFeatureSelection(
                                widget.parentContext, ChatInputMode.featureReasoning);
                          },
                        ),

                        // 3. WEB SEARCH
                        FeaturesSheetButton(
                          iconPath: 'assets/icons/world.svg',
                          title: l10n.featureWebSearchTitle,
                          description: l10n.featureWebSearchDescription,
                          isSelected: inputProvider.enableWebSearch,
                          onTap: () {
                            _prepareForTextFeature(context);
                            inputProvider.toggleWebSearch();
                            Navigator.pop(context);
                          },
                        ),

                        // 5. STUDY & LEARN
                        FeaturesSheetButton(
                          iconPath: 'assets/icons/study.svg',
                          title: l10n.featureStudyTitle,
                          description: l10n.featureStudyDescription,
                          isSelected: currentMode == ChatInputMode.study,
                          onTap: () {
                            _prepareForTextFeature(context);
                            Navigator.pop(context);
                            _handleFeatureSelection(widget.parentContext, ChatInputMode.study);
                          },
                        ),

                        // 6. QUIZZES
                        FeaturesSheetButton(
                          iconPath: 'assets/icons/test.svg',
                          title: l10n.featureQuizzesTitle,
                          description: l10n.featureQuizzesDescription,
                          isSelected: currentMode == ChatInputMode.quiz,
                          onTap: () {
                            _prepareForTextFeature(context);
                            Navigator.pop(context);
                            _handleFeatureSelection(widget.parentContext, ChatInputMode.quiz);
                          },
                        ),

                        // 7. EXPLORE
                        if (userProvider.subscription.isActive)
                          FeaturesSheetButton(
                            iconData: Icons.visibility,
                            title: l10n.explore,
                            description: l10n.featureExploreDescription,
                            onTap: () {
                              Navigator.pop(context);
                              showModelSelectionSheet(
                                context: widget.parentContext,
                                localizations: l10n,
                                currentModelId: widget.parentContext
                                        .read<ChatSessionProvider>()
                                        .modelId ??
                                    '',
                                initialModels: widget.parentContext
                                    .read<ChatSessionProvider>()
                                    .allModels,
                                onModelSelected: (String id) {
                                  final modelService =
                                      widget.parentContext.read<ModelService>();
                                  final selectionService =
                                      widget.parentContext.read<SelectionService>();
                                  final langCode =
                                      Localizations.localeOf(widget.parentContext)
                                          .languageCode;
                                  final model = modelService.getPreciseModelData(
                                    id,
                                    langCode: langCode,
                                  );
                                  selectionService.switchActiveModel(model);
                                },
                              );
                            },
                          ),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- LOGIC HELPERS ---

/// Logic for "Study" & "Quizzes": Formats input with prefix and sends.
void _handleFeatureSelection(BuildContext context, ChatInputMode mode) {
  final provider = context.read<InputProvider>();
  provider.clearWebSearch();

  // [CHANGED] Toggle logic: If already selected, clear it.
  if (provider.featureMode == mode) {
    provider.clearFeatureMode();
  } else {
    provider.setFeatureMode(mode);
  }
}

/// Ensures text-only features run on a compatible text model.
/// If current model is offline or generation-focused, switch back to dynamic chat.
void _prepareForTextFeature(BuildContext context) {
  final inputProvider = context.read<InputProvider>();
  final sessionProvider = context.read<ChatSessionProvider>();
  final currentModel = sessionProvider.selectedModel;

  final bool isOfflineModel = currentModel?.isServerSide == false;
  final bool isGenerationFocused = currentModel?.outputs['image'] == true ||
      currentModel?.outputs['audio'] == true ||
      currentModel?.outputs['video'] == true ||
      currentModel?.category == 'image' ||
      currentModel?.category == 'audio' ||
      currentModel?.category == 'video';
  final bool isOfflineFeature =
      inputProvider.featureMode == ChatInputMode.offline;

  if (isOfflineFeature) {
    inputProvider.clearFeatureMode();
  }

  if (isOfflineModel || isGenerationFocused) {
    _selectDynamicModel(context);
  }
}

void _selectDynamicModel(BuildContext context) {
  final inputProvider = context.read<InputProvider>();
  final sessionProvider = context.read<ChatSessionProvider>();

  if (inputProvider.featureMode == ChatInputMode.offline) {
    inputProvider.clearFeatureMode();
  }

  // Dynamic chat is provider-native; do not fallback to arbitrary models.
  sessionProvider.startDynamicConversation(savePreference: true);
}

class FeatureMediaRow extends StatelessWidget {
  const FeatureMediaRow({
    super.key,
    required this.isSelected,
    required this.canGenerate,
    required this.isUltra,
    required this.onPick,
  });

  final bool Function(String) isSelected;
  final bool Function(String) canGenerate;
  final bool isUltra;
  final void Function(String type, String costKey) onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final items = [
      ('image', 'image', 'make', l.featureImageShort, l.featureCreateImageDescription),
      ('video', 'video', 'video', l.featureVideoShort, l.featureCreateVideoDescription),
      ('music', 'speech', 'music', l.featureMusicShort, l.featureCreateMusicDescription),
      ('audio', 'speech', 'voice', l.featureVoiceShort, l.featureCreateAudioDescription),
    ];
    return Row(children: [
      for (final (type, cost, icon, label, hint) in items) ...[
        if (type != 'image') const SizedBox(width: 7),
        Expanded(
          child: FeaturesSheetButton(
            key: ValueKey('feature_$type'),
            title: label,
            description: hint,
            layout: FeatureLayout.generation,
            iconPath: 'assets/icons/$icon.svg',
            isSelected: isSelected(type),
            isDisabled: (type != 'video' || isUltra) && !canGenerate(cost),
            onTap: () => onPick(type, cost),
          ),
        ),
      ],
    ]);
  }
}
