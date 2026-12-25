part of '../view.dart';

/// Mounts the Voice Mode overlay for its whole life INCLUDING the exit
/// animation: `InputProvider.isVoiceModeActive` flips off the moment the
/// user exits, and the overlay still needs a few hundred milliseconds to
/// fade/scale away before being unmounted.
class _VoiceOverlayHost extends StatefulWidget {
  const _VoiceOverlayHost({
    required this.active,
    required this.panelHeight,
    required this.bottomSafe,
  });

  final bool active;
  final ValueListenable<double> panelHeight;
  final double bottomSafe;

  @override
  State<_VoiceOverlayHost> createState() => _VoiceOverlayHostState();
}

class _VoiceOverlayHostState extends State<_VoiceOverlayHost> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _shown = widget.active;
  }

  @override
  void didUpdateWidget(_VoiceOverlayHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_shown) {
      setState(() => _shown = true);
    }
    // Deactivation does NOT hide the host: the overlay animates itself out
    // and calls back here through [VoiceSessionOverlay.onExited].
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    if (!_shown) return const SizedBox.shrink();
    return VoiceSessionOverlay(
      active: widget.active,
      panelHeight: widget.panelHeight,
      bottomSafe: widget.bottomSafe,
      onExited: () {
        if (mounted) setState(() => _shown = false);
      },
    );
  }
}

class _BriefingOverlayWrapper extends StatelessWidget {
  final ValueChanged<double>? onVisibleHeightChanged;
  final VoidCallback? onPremiumTap;

  const _BriefingOverlayWrapper({
    this.onVisibleHeightChanged,
    this.onPremiumTap,
  });

  bool _usesDynamicChatAllowance(ModelEntity? model, bool isDynamicChat) {
    if (isDynamicChat || model == null) return true;

    final baseModelId = model.baseModelId?.trim().toLowerCase();
    return baseModelId == 'dynamic' || baseModelId == 'cortex/auto';
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    final creditsManager = context.read<CreditsManager>();
    final modelService = context.read<ModelService>();
    final session = context.watch<ChatSessionProvider>();
    final conv = context.watch<ConversationProvider>();
    final input = context.read<InputProvider>();
    final appInitializer = context.watch<AppInitializer>();
    final userProvider = context.watch<UserProvider>();

    final langCode = Localizations.localeOf(context).languageCode;

    final isOffline = !Utils.isServerSideModel(
      session.modelId,
      langCode: langCode,
      modelService: modelService,
    );

    final isDownloaded =
        context
            .read<ModelLocalStateProvider>()
            .downloadCompleted[session.modelId] ??
        false;
    final modelMissing = !session.isDynamicChat && isOffline && !isDownloaded;

    final isLimitExceeded =
        session.chatLimitManager?.isLimitExceeded(conv.messages) ?? false;

    final currentModel = session.selectedModel;
    final usesDynamicChatAllowance = _usesDynamicChatAllowance(
      currentModel,
      session.isDynamicChat,
    );
    final isVideoModel =
        currentModel != null &&
        (currentModel.outputs['video'] == true ||
            currentModel.category == 'video');

    bool isCurrentModelFal = false;
    if (session.modelId != null) {
      try {
        final model = modelService.getPreciseModelData(
          session.modelId!,
          langCode: langCode,
        );
        final isImageOutput =
            model.outputs['image'] == true || model.category == 'image';
        // Image generation may use the server's alternate providers, so Fal
        // maintenance should not block the fallback route for image models.
        isCurrentModelFal =
            model.source.toLowerCase() == 'fal' && !isImageOutput;
      } catch (_) {}
    }

    return AnimatedBuilder(
      animation: creditsManager.totalCreditsNotifier,
      builder: (context, _) {
        final totalCredits = creditsManager.totalCreditsNotifier.value;
        return BriefingOverlay(
          availableCredits: totalCredits,
          debtFloor: creditsManager.debtFloor,
          renewalAt: creditsManager.nextDailyRenewal(),
          photoSelected: input.hasAttachments,
          isOfflineModel: isOffline,
          modelMissing: modelMissing,
          limitReached: isLimitExceeded,
          isStorageSufficient: session.isStorageSufficient,
          isPremiumModel: usesDynamicChatAllowance
              ? false
              : session.isCurrentModelPremium,
          isVideoModel: usesDynamicChatAllowance ? false : isVideoModel,
          isSubscribed: session.isUserSubscribed,
          userTier: userProvider.subscription.effectiveTier,
          isDynamicChat: usesDynamicChatAllowance,
          isSearchEnabled: input.enableWebSearch,
          isFalOffline: appInitializer.isFalOffline && isCurrentModelFal,
          isUserStateReady: userProvider.isUserStateReady,
          conversationId: conv.conversationID,
          inappropriate: false,
          onVisibleHeightChanged: onVisibleHeightChanged,
          onPremiumTap: onPremiumTap,
          onVideoUpgrade: () => openNextSubscriptionStep(
            context, minimumTier: SubscriptionTier.ultra),
        );
      },
    );
  }
}
