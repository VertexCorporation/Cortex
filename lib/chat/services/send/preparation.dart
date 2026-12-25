part of '../send.dart';

extension _SendPreparation on SendService {
  ({String api, String ui}) _routeTurn({
    required String? apiModelIdForSend,
    required String originalUiModelId,
    required bool selectedModelIsServerSide,
    required CreditsManager creditsManager,
    required ChatSessionProvider sessionProvider,
    required AppLocalizations localizations,
    required ChatInputMode activeMode,
    required String text,
    required List<String> currentAttachmentPaths,
    required String langCode,
    required bool hasVisualContent,
    required bool hasInternet,
    required ModelLocalStateProvider localState,
    required String errorMessage,
  }) {
    if (lowCreditsForcesDynamicChat(
      canChooseModel: creditsManager.canChooseModel,
      selectedModelIsServerSide: selectedModelIsServerSide,
    )) {
      apiModelIdForSend = 'cortex/auto';
      originalUiModelId = 'cortex/auto';
    } else if (!creditsManager.canChooseModel) {
      debugPrint(
        "[SendService] Credits below the full band; local model '$apiModelIdForSend' stays on-device — offline inference is never credit-gated and never falls back to cortex/auto.",
      );
    }

    if (activeMode == ChatInputMode.musicGeneration ||
        activeMode == ChatInputMode.videoGeneration) {
      // Keep history multimodal. Fulcrum selects the model after it has
      // resolved the number of images in this or the previous turn.
      apiModelIdForSend = 'cortex/auto';
    } else {
      final intentResolvedModelId = _mediaRouter.resolveAttachmentIntentModelId(
        currentModelId: apiModelIdForSend ?? 'cortex/auto',
        text: text,
        attachments: currentAttachmentPaths,
        langCode: langCode,
        isUserSubscribed: sessionProvider.isUserSubscribed,
      );
      if (intentResolvedModelId != null) {
        apiModelIdForSend = intentResolvedModelId;
      }
    }

    // Smart Selection Logic
    if (activeMode != ChatInputMode.musicGeneration &&
        apiModelIdForSend != null &&
        apiModelIdForSend != 'cortex/auto') {
      final ModelEntity entity = _modelService.getPreciseModelData(
        apiModelIdForSend,
        langCode: langCode,
      );

      if (hasVisualContent && entity.category == 'chat' &&
          (entity.variants == null || entity.variants!.isEmpty) &&
          entity.modalities['image'] != true) {
        throw ApiException(localizations.visionUnavailable, code: 'VISION_UNAVAILABLE');
      }
      if (entity.variants != null && entity.variants!.isNotEmpty) {
        apiModelIdForSend = selectVariantId(
          entity.variants!.values.toList(),
          offline: entity.type == 'offline' ||
              (!hasInternet && !entity.isServerSide),
          downloaded: (id) => localState.downloadCompleted[id] == true,
          visual: hasVisualContent,
          visionUnavailable: localizations.visionUnavailable,
        );
      }
    }

    // =======================================================================
    // INTERCEPT MEDIA EDITING BOTS WITH MISSING MEDIA
    // =======================================================================
    if (activeMode != ChatInputMode.musicGeneration &&
        apiModelIdForSend != null &&
        apiModelIdForSend != 'cortex/auto') {
      final ModelEntity entity = _modelService.getPreciseModelData(
        apiModelIdForSend,
        langCode: langCode,
      );
      final String cat = entity.category;

      final bool demandsImage =
          cat == 'image' && entity.modalities['image'] == true;
      final bool demandsVideo =
          cat == 'video' && entity.modalities['video'] == true;
      final bool demandsAudio =
          cat == 'audio' && entity.modalities['audio'] == true;

      if ((demandsImage || demandsVideo || demandsAudio) &&
          currentAttachmentPaths.isEmpty) {
        // Route the request gracefully back to a text LLM so it can answer properly
        apiModelIdForSend = "cortex/auto";
      }
    }

    if (apiModelIdForSend == null) {
      throw ApiException(errorMessage);
    }

    if (apiModelIdForSend == 'dynamic') {
      apiModelIdForSend = 'cortex/auto';
    }

    // Circuit breaker: skip models that have repeatedly failed this session
    if (apiModelIdForSend != 'cortex/auto' &&
        _circuitBreaker.isFailed(apiModelIdForSend)) {
      if (activeMode == ChatInputMode.musicGeneration) {
        throw ApiException(
          localizations.musicGenerationUnavailable,
          code: 'MUSIC_MODEL_UNAVAILABLE',
        );
      }
      debugPrint(
        "SendService: Circuit breaker triggered for '$apiModelIdForSend'. Skipping to cortex/auto.",
      );
      apiModelIdForSend = 'cortex/auto';
    }
    return (api: apiModelIdForSend, ui: originalUiModelId);
  }

  Future<void> Function(String)? _startTitleGeneration({
    required String newConvId,
    required String defaultTitle,
    required String text,
    required List<String> currentAttachmentPaths,
    required bool isServerSide,
    required bool hasInternet,
    required String langCode,
  }) {
    Future<void> applyTitle(String title) async {
      final cleanTitle = generatedChatTitle(title);
      if (cleanTitle.isEmpty) return;
      final persisted = await ChatStorageService.renameConversation(
        newConvId,
        cleanTitle,
        source: text.isEmpty ? 'titlegen_sse' : 'titlegen',
        expectedCurrentTitle: defaultTitle,
      );
      if (persisted != null &&
          _conversationProvider.conversationID == newConvId) {
        _conversationProvider.updateConversationTitle(persisted);
      }
    }

    if (text.isEmpty && currentAttachmentPaths.isNotEmpty) {
      return applyTitle;
    } else if (text.isNotEmpty &&
        shouldGenerateTitleRemotely(
          isServerSide: isServerSide,
          hasInternet: hasInternet,
        )) {
      // A connected on-device chat shares only a bounded first
      // message for its title. Never wait for it to send the chat.
      unawaited(
        _apiService
            .generateChatTitle(
              text.characters.take(2000).toString(),
              'You are a chat title generator. Use up to six words in the language of the user message.',
              'Return the plain title only. No markdown, quotes or explanation.',
              langCode: langCode,
            )
            .then((title) async {
              if (title != null) await applyTitle(title);
            })
            .catchError((Object error) {
              debugPrint('[TitleGen] Keeping the initial title.');
            }),
      );
    }
    return null;
  }

  FirewallVerdict _checkPrompt(
    String text,
    bool isContinue,
    AppLocalizations localizations,
  ) {
    // PROMPT FIREWALL: every model (offline and online) is shielded from
    // jailbreak / prompt-injection payloads. A blocked turn never reaches
    // a model; the fixed continuation instruction is trusted client text.
    // The window of recent user turns catches an attack split across
    // several messages.
    final FirewallVerdict firewallVerdict = isContinue
        ? FirewallVerdict.clean
        : PromptFirewall.inspectConversation(
            recentUserTurnsBefore(_conversationProvider.messages, text),
            text,
          );
    if (firewallVerdict.action != FirewallAction.allow) {
      // Signal ids and score only — never message contents.
      debugPrint('[PromptFirewall] request checked');
    }
    if (firewallVerdict.isBlocked) {
      throw ApiException(
        localizations.errorPromptFlagged,
        code: 'PROMPT_FIREWALL_BLOCKED',
      );
    }
    return firewallVerdict;
  }

  void _traceMedia(
    List<String> currentAttachmentPaths,
    String apiModelIdForSend,
    bool isAutoRouter,
    bool isServerSide,
    String? generationTarget,
  ) {
    // MEDIA REQUEST INSTRUMENTATION (safe metadata only — never content).
    // Mirrors the server's [MEDIA] log so any media failure can be traced
    // end-to-end: what the client attached, which model was pinned, whether
    // the pin was manual or dynamic, and where execution went.
    debugPrint(
      '[MediaTrace] attachments: image='
      '${currentAttachmentPaths.where(_mediaRouter.isImageFile).length} '
      'video=${currentAttachmentPaths.where(_mediaRouter.isVideoFile).length} '
      'audio=${currentAttachmentPaths.where(_mediaRouter.isAudioFile).length} | '
      'pinnedModel=$apiModelIdForSend '
      '(${isAutoRouter ? 'dynamic' : 'manual'}) | '
      'serverSide=$isServerSide | generationTarget=$generationTarget',
    );
  }
}
