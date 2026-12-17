import 'package:cortex/integrations/screen.dart';
import 'package:cortex/chat/services/extensions.dart';
import 'package:cortex/design.dart';
// lib/chat/screen/widgets/bottom/panels/features/sheet.dart

import 'package:cortex/app.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/select.dart';
import 'package:cortex/chat/services/generation.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/navigation.dart';
import 'package:cortex/rag/screens/documents.dart';
import 'package:cortex/theme.dart';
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
import 'package:shimmer/shimmer.dart';
import 'package:camera/camera.dart';

import '../../input/service.dart';
import '../attachments/button.dart';

Future<void> showFeaturesSheet({
  required BuildContext context,
  required TextEditingController controller,
}) async {
  FocusScope.of(context).unfocus();

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxWidth: CortexDesign.modelSheetWidth(MediaQuery.sizeOf(context).width),
    ),
    builder: (BuildContext modalContext) {
      return ScaledBottomSheet(
        child: _FeaturesSheetContent(
          controller: controller,
          parentContext: context,
        ),
      );
    },
  );
}

class _FeaturesSheetContent extends StatefulWidget {
  final TextEditingController controller;
  final BuildContext parentContext;

  const _FeaturesSheetContent({
    required this.controller,
    required this.parentContext,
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
    final screenWidth = CortexDesign.modelSheetWidth(
      MediaQuery.sizeOf(context).width,
    );
    final screenHeight = MediaQuery.sizeOf(context).height;
    final double topRadius = CortexDesign.visualWidth(screenWidth) * 0.07;
    final double contentHorizontalPadding = screenWidth >= 600
        ? 24
        : screenWidth * 0.05;
    final double itemGap = screenWidth >= 600 ? 12 : screenWidth * 0.03;
    final l10n = AppLocalizations.of(context)!;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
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
    final currentMode = inputProvider.featureMode;
    final currentModel = sessionProvider.selectedModel;
    final bool isOfflineModelSelected = currentModel?.type == 'offline';
    return Container(
      constraints: BoxConstraints(
        maxHeight: screenHeight * (screenWidth >= 600 ? 0.82 : 0.55),
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          Center(
            child: Container(
              margin: EdgeInsets.symmetric(vertical: screenHeight * 0.012),
              width: CortexDesign.visualWidth(screenWidth) * 0.12,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.86),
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
                  bottom: MediaQuery.of(context).padding.bottom + 16.0,
                ),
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
                            ? (snapshot.hasData && snapshot.data!.isNotEmpty)
                            : !snapshot.hasData || snapshot.data!.isNotEmpty;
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

                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          final double itemWidth =
                              (screenWidth -
                                  2 * contentHorizontalPadding -
                                  2 * itemGap) /
                              3;
                          final double borderRadius =
                              CortexDesign.visualWidth(screenWidth) * 0.04;

                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: contentHorizontalPadding,
                            ),
                            child: Shimmer.fromColors(
                              baseColor: AppColors.shimmerBase,
                              highlightColor: AppColors.shimmerHighlight,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: List.generate(3, (index) {
                                  return Container(
                                    width: itemWidth,
                                    height: screenWidth >= 600
                                        ? 100
                                        : itemWidth,
                                    decoration: BoxDecoration(
                                      color: AppColors.shimmerBase,
                                      borderRadius: BorderRadius.circular(
                                        borderRadius,
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          );
                        }

                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: contentHorizontalPadding,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. File — always available
                              Expanded(
                                child: AttachmentSheetButton(
                                  iconPath: 'assets/icons/attachment.svg',
                                  label: l10n.actionFile,
                                  onTap: () {
                                    Navigator.pop(context);
                                    inputService.pickFile(
                                      context,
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
                                  child: AttachmentSheetButton(
                                    iconPath: 'assets/icons/camera.svg',
                                    label: l10n.actionCamera,
                                    onTap: () {
                                      Navigator.pop(context);
                                      inputService.pickMediaAction(
                                        context,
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
                                  child: AttachmentSheetButton(
                                    iconPath: 'assets/icons/gallery.svg',
                                    label: l10n.actionGallery,
                                    onTap: () {
                                      Navigator.pop(context);
                                      inputService.pickMediaAction(
                                        context,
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
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        contentHorizontalPadding,
                        20,
                        contentHorizontalPadding,
                        8,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          l10n.featuresTitle,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryColor.inverted.withValues(
                              alpha: .7,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // --- /ATTACHMENTS ---

                    FeaturesSheetButton(
                      iconPath: 'assets/icons/integrations.svg',
                      title: tr ? 'Eklentiler' : 'Extensions',
                      description: tr
                          ? 'Composio ile uygulamalarını bağla'
                          : 'Connect your apps with Composio',
                      onTap: () {
                        Navigator.pop(context);
                        openIntegrations();
                      },
                    ),
                    ExpansionTile(
                      key: const PageStorageKey('cortex-quick-tools'),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      tilePadding: EdgeInsets.symmetric(
                        horizontal: contentHorizontalPadding,
                      ),
                      leading: Icon(
                        Icons.extension_outlined,
                        color: AppColors.primaryColor.inverted,
                      ),
                      title: Text(
                        tr ? 'Hızlı araçlar' : 'Quick tools',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryColor.inverted,
                        ),
                      ),
                      subtitle: Text(
                        tr
                            ? 'Metin araçları, video ve animasyon'
                            : 'Text tools, video and animation',
                        style: TextStyle(
                          color: AppColors.tertiaryColor,
                          fontSize: 12,
                        ),
                      ),
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: contentHorizontalPadding,
                            vertical: 8,
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final tool in DraftExtension.values)
                                ActionChip(
                                  backgroundColor: AppColors.secondaryColor,
                                  side: BorderSide(color: AppColors.border),
                                  shape: const StadiumBorder(),
                                  label: Text(
                                    tr ? tool.trTitle : tool.enTitle,
                                    style: TextStyle(
                                      color: AppColors.primaryColor.inverted,
                                    ),
                                  ),
                                  onPressed: () {
                                    final draft = widget.controller;
                                    final text = tool.apply(draft.text, tr);
                                    if (text.length > 4000) {
                                      ScaffoldMessenger.of(
                                        widget.parentContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            tr
                                                ? 'Metin 4000 karakteri aşıyor.'
                                                : 'Text exceeds 4000 characters.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    if (!isOfflineModelSelected &&
                                        (currentModel?.outputs['text'] ==
                                                false ||
                                            [
                                              'image',
                                              'video',
                                              'audio',
                                            ].contains(
                                              currentModel?.category,
                                            ))) {
                                      _selectDynamicModel(context);
                                    }
                                    if (currentMode != ChatInputMode.offline) {
                                      inputProvider.clearFeatureMode();
                                    }
                                    draft.value = TextEditingValue(
                                      text: text,
                                      selection: TextSelection.collapsed(
                                        offset: text.length,
                                      ),
                                    );
                                    Navigator.pop(context);
                                  },
                                ),
                            ],
                          ),
                        ),
                        if (!kIsWeb &&
                            defaultTargetPlatform == TargetPlatform.android)
                          FeaturesSheetButton(
                            iconData: Icons.video_library_outlined,
                            title: tr ? 'Video analizi' : 'Video analysis',
                            description: tr
                                ? 'Çevrim içi sohbet için altı kare ekle. Ses dahil değil.'
                                : 'Add six frames to online chat. No audio.',
                            isDisabled:
                                inputProvider.isAttachmentLoading ||
                                inputProvider.attachmentCount >= 9,
                            onTap: () {
                              final parent = widget.parentContext;
                              final draft = widget.controller;
                              Navigator.pop(context);
                              inputService.attachVideoFrames(parent, draft);
                            },
                          ),
                        FeaturesSheetButton(
                          iconData: Icons.animation_rounded,
                          title: tr ? 'Animasyon oluştur' : 'Create animation',
                          description: tr
                              ? 'Ultra ile sahneni animasyonlu videoya dönüştür.'
                              : 'Turn your scene into animated video with Ultra.',
                          onTap: () {
                            final parent = widget.parentContext;
                            final draft = widget.controller;
                            final sub = userProvider.subscription;
                            Navigator.pop(context);
                            if (!sub.isActive ||
                                (sub.tier != SubscriptionTier.ultra &&
                                    sub.mode != SubscriptionMode.lifetime)) {
                              navigateToScreen(
                                const FundsScreen(initialPlanType: 'ultra'),
                                direction: const Offset(1, 0),
                              );
                              return;
                            }
                            if (!mediaAvailable ||
                                !creditsManager.canGenerate('video')) {
                              navigateToScreen(
                                const FundsScreen(),
                                direction: const Offset(1, 0),
                              );
                              return;
                            }
                            final prefix = tr
                                ? 'Akıcı hareketlerle kısa bir animasyon oluştur: '
                                : 'Create a short animation with fluid motion: ';
                            final text = draft.text;
                            if (currentMode == ChatInputMode.videoGeneration) {
                              inputProvider.clearFeatureMode();
                            }
                            setGenerationFeatureMode(
                              parent,
                              targetType: 'video',
                            );
                            if (!text.startsWith(prefix)) {
                              draft.value = TextEditingValue(
                                text: prefix + text,
                                selection: TextSelection.collapsed(
                                  offset: prefix.length + text.length,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    // 1. USE OFFLINE
                    FeaturesSheetButton(
                      iconPath: 'assets/icons/context.svg',
                      title: l10n.useOffline,
                      description: l10n.useOfflineDescription,
                      isSelected:
                          currentMode == ChatInputMode.offline ||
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
                          context,
                          ChatInputMode.featureReasoning,
                        );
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

                    // 3.5 DOCUMENT CHAT (RAG)
                    FeaturesSheetButton(
                      iconPath: 'assets/icons/attachment.svg',
                      title: l10n.ragFeatureTitle,
                      description: l10n.ragFeatureDescription,
                      isSelected: inputProvider.ragEnabled,
                      onTap: () {
                        Navigator.pop(context);
                        navigateToScreen(
                          const DocumentLibraryScreen(),
                          direction: const Offset(1.0, 0.0),
                        );
                      },
                    ),

                    // 4. CREATE IMAGE (Make)
                    FeaturesSheetButton(
                      iconPath: 'assets/icons/make.svg',
                      title: l10n.featureCreateImageTitle,
                      description: l10n.featureCreateImageDescription,
                      isSelected: currentMode == ChatInputMode.imageGeneration,
                      // Disabled while the balance cannot cover the
                      // published image cost (or the band is not full);
                      // re-evaluated on every sheet rebuild (UserProvider
                      // watch) — the tap-gate below stays as a safety net.
                      // Taps route low balances to Funds below instead of
                      // leaving a disabled, non-responsive row.
                      isDisabled: false,
                      onTap: () {
                        Navigator.pop(context);
                        // Band gate + per-operation affordability gate: the
                        // server charges each lane its published default
                        // (operationCosts), so a full band with a balance
                        // too thin for the lane routes to Funds instead of
                        // arming a request that would be refused.
                        if (!mediaAvailable ||
                            !creditsManager.canGenerate('image')) {
                          navigateToScreen(
                            const FundsScreen(),
                            direction: const Offset(1.0, 0.0),
                          );
                          return;
                        }
                        setGenerationFeatureMode(
                          widget.parentContext,
                          targetType: 'image',
                        );
                      },
                    ),

                    FeaturesSheetButton(
                      iconData: Icons.music_note_outlined,
                      title: l10n.featureCreateMusicTitle,
                      description: l10n.featureCreateMusicDescription,
                      isSelected: currentMode == ChatInputMode.musicGeneration,
                      isDisabled: false,
                      onTap: () {
                        Navigator.pop(context);
                        if (!mediaAvailable ||
                            !creditsManager.canGenerate('speech')) {
                          navigateToScreen(
                            const FundsScreen(),
                            direction: const Offset(1.0, 0.0),
                          );
                          return;
                        }
                        setGenerationFeatureMode(
                          widget.parentContext,
                          targetType: 'music',
                        );
                      },
                    ),

                    // 4. CREATE AUDIO
                    FeaturesSheetButton(
                      iconPath: 'assets/icons/voice.svg',
                      title: l10n.featureCreateAudioTitle,
                      description: l10n.featureCreateAudioDescription,
                      isSelected: currentMode == ChatInputMode.audioGeneration,
                      // Disabled while the balance cannot cover the
                      // published speech cost — the client's audio
                      // generation maps to the server's 'speech' lane.
                      isDisabled: false,
                      onTap: () {
                        Navigator.pop(context);
                        // Same band gate, plus the per-operation
                        // affordability gate. The server routes audio
                        // generation to its 'speech' lane, so the cost check
                        // uses that lane's published default.
                        if (!mediaAvailable ||
                            !creditsManager.canGenerate('speech')) {
                          navigateToScreen(
                            const FundsScreen(),
                            direction: const Offset(1.0, 0.0),
                          );
                          return;
                        }
                        setGenerationFeatureMode(
                          widget.parentContext,
                          targetType: 'audio',
                        );
                      },
                    ),

                    // 4.5. CREATE VIDEO
                    Builder(
                      builder: (context) {
                        final subscription = userProvider.subscription;
                        final bool isUltra =
                            subscription.isActive &&
                            (subscription.tier == SubscriptionTier.ultra ||
                                subscription.mode == SubscriptionMode.lifetime);
                        return FeaturesSheetButton(
                          iconPath: 'assets/icons/video.svg',
                          title: l10n.featureCreateVideoTitle,
                          description: l10n.featureCreateVideoDescription,
                          isSelected:
                              currentMode == ChatInputMode.videoGeneration,
                          // Ultra-only lane: a non-ultra user keeps the
                          // tappable tier upsell; an ultra user with an
                          // unaffordable balance gets the disabled
                          // affordance instead of arming a request the
                          // server will refuse.
                          // The tap handler routes low balances to Funds.
                          isDisabled: false,
                          onTap: () {
                            Navigator.pop(context);
                            // Same band gate, plus the per-operation
                            // affordability gate: video's published default
                            // (500 credits) can exceed a thin full-band
                            // balance, which would be refused server-side.
                            if (!mediaAvailable ||
                                !creditsManager.canGenerate('video')) {
                              navigateToScreen(
                                const FundsScreen(),
                                direction: const Offset(1.0, 0.0),
                              );
                              return;
                            }
                            if (isUltra) {
                              setGenerationFeatureMode(
                                widget.parentContext,
                                targetType: 'video',
                              );
                            } else {
                              navigateToScreen(
                                const FundsScreen(initialPlanType: 'ultra'),
                                direction: const Offset(1.0, 0.0),
                              );
                            }
                          },
                        );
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
                        _handleFeatureSelection(context, ChatInputMode.study);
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
                        _handleFeatureSelection(context, ChatInputMode.quiz);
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
                            currentModelId:
                                widget.parentContext
                                    .read<ChatSessionProvider>()
                                    .modelId ??
                                '',
                            initialModels: widget.parentContext
                                .read<ChatSessionProvider>()
                                .allModels,
                            onModelSelected: (String id) {
                              final modelService = widget.parentContext
                                  .read<ModelService>();
                              final selectionService = widget.parentContext
                                  .read<SelectionService>();
                              final langCode = Localizations.localeOf(
                                widget.parentContext,
                              ).languageCode;
                              final model = modelService.getPreciseModelData(
                                id,
                                langCode: langCode,
                              );
                              selectionService.switchActiveModel(model);
                            },
                          );
                        },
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

  final bool isOfflineModel = currentModel?.type == 'offline';
  final bool isGenerationFocused =
      currentModel?.outputs['image'] == true ||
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

  // Dynamic chat is provider-native; do not fallback to arbitrary models (e.g. neuro).
  sessionProvider.startDynamicConversation(savePreference: true);
}
