part of '../send.dart';

extension _SendDispatch on SendService {
  Future<bool> _dispatchMessage({
    required BuildContext context,
    required bool webSearchRequested,
    required AppLocalizations localizations,
    required List<Plugin> selectedPlugins,
    required bool isRegenerate,
    required Message? retryUserMessage,
    required int? regenerateAiIndex,
    required String? overrideModelId,
    required bool isHidden,
    required bool flowMode,
    required String? flowParticipant,
    required bool flowParticipantTurn,
    required bool isContinue,
    required ChatSessionProvider sessionProvider,
    required bool flux,
    required String? notificationOwner,
    required String? retryPlugins,
    required String? pluginOwner,
    required int cancelEpoch,
    required String text,
    required List<String> currentAttachmentPaths,
    required String? startingConversation,
    required ChatInputMode activeMode,
    required String? skill,
  }) async {
    final journey = TurnJourney(
      isContinue ? 'continue' : isRegenerate ? 'regenerate' :
          retryUserMessage != null ? 'retry' : flowMode ? 'flow' : 'new',
      currentAttachmentPaths.isNotEmpty,
      enabled: !isHidden && !flowParticipantTurn,
    );
    var nativePending = false;
    final displayText = text;
    // _isSending guard replaced by per-conversation tracking below.

    // Declare target state outside try so catch/finally can clean up the
    // exact conversation that launched this request.
    String? targetConvId;
    int? targetAiMessageIndex;
    String? targetModelIdForSend;
    bool targetIsServerSide = false;

    // Generation lane ('image' | 'video' | 'audio') and conversation
    // language, hoisted for the same reason: the catch reads them as the
    // credit-recovery context when Fulcrum refuses the request with a
    // insufficient-credit typed error.
    String? generationTarget;
    String? langCode;

    // Only a new, persisted, attachment-only conversation needs an SSE
    // title. Text titles use the separate endpoint so short streams cannot
    // close before the title arrives.
    Future<void> Function(String)? receiveMediaTitle;
    try {
      // 2. FEATURE MODES (Study, Quiz, etc.)
      final bool enableThinkingMode =
          activeMode == ChatInputMode.featureReasoning;
      String textForApi = text;
      if (isContinue) {
        // CONTINUATION INSTRUCTION (model-facing, fixed English): the partial
        // answer is already in context (appended manually by the response
        // loop); this turn only instructs the resume.
        textForApi = "Continue your previous response exactly where it stopped. Resume mid-sentence without repeating any earlier text, and finish the response.";
      }

      // Generation feature modes (Create Image/Video/Audio) do NOT modify
      // the text on the client. Only a generation key is sent to the server,
      // which routes directly to the matching model group and prepends the
      // canonical prefix itself (see Fulcrum's gateway/router).
      // Hoisted above the try (see the target state block) so the catch can
      // tell which operation the refused request was attempting.
      generationTarget = switch (activeMode) {
        ChatInputMode.imageGeneration => 'image',
        ChatInputMode.videoGeneration => 'video',
        ChatInputMode.audioGeneration => 'audio',
        ChatInputMode.musicGeneration => 'music',
        _ => null,
      };

      // 3. MODEL RESOLUTION
      String? apiModelIdForSend;
      final errorMessage = localizations.errorNoModelsAvailable;

      final localState = context.read<ModelLocalStateProvider>();
      // Hoisted like generationTarget: the credit-recovery prompt needs the
      // conversation's language when the lightweight model composes the
      // natural refusal acknowledgment.
      langCode = Localizations.localeOf(context).languageCode;
      // Read before the await below; the context must not be touched across it.
      final creditsManager = context.read<CreditsManager>();
      var originalUiModelId =
          overrideModelId ??
          (sessionProvider.isDynamicChat
              ? 'cortex/auto'
              : sessionProvider.modelId) ??
          'cortex/auto';

      if (overrideModelId != null && overrideModelId.isNotEmpty) {
        apiModelIdForSend = overrideModelId;
      } else if (sessionProvider.isDynamicChat) {
        apiModelIdForSend = 'cortex/auto';
      } else {
        apiModelIdForSend = sessionProvider.modelId;
      }

      // Credit policy applies only to server selections. See policies.dart.
      final bool selectedModelIsServerSide = Utils.isServerSideModel(
        apiModelIdForSend,
        langCode: langCode,
        modelService: _modelService,
      );
      // Only local variants and optional remote title generation need
      // a reachability hint. Cloud chat uses the gateway's actual response.
      final owner = PluginClient.signedIn;
      var implicit = false;
      if (selectedModelIsServerSide && owner != null && owner == notificationOwner &&
          selectedPlugins.isEmpty && retryUserMessage == null && !isRegenerate &&
          !flux && !isContinue && !flowMode && !isHidden && generationTarget == null &&
          !_inputProvider.isVoiceModeActive && text.trim().isNotEmpty) {
        final catalog = PluginCatalog(PluginClient(owner), langCode);
        try {
          await catalog.refreshAccounts().timeout(const Duration(seconds: 2));
          final matches = matchingApps(text, catalog.installed.values);
          if (matches.isNotEmpty && owner == PluginClient.signedIn) {
            selectedPlugins = matches;
            pluginOwner = owner;
            implicit = true;
            retryPlugins = jsonEncode({
              for (final p in matches) p.slug: {'account': p.account, 'name': p.name, 'implicit': true},
            });
          }
        } catch (_) {
          // A failed lookup grants no capabilities. Plain chat remains available.
        } finally {
          catalog.dispose();
        }
        if (!context.mounted || _apiService.cancelEpoch != cancelEpoch ||
            startingConversation != _conversationProvider.conversationID ||
            owner != PluginClient.signedIn) throw UserCancelledException();
      }
      if (retryUserMessage != null && retryPlugins != null) {
        if (pluginOwner == null) {
          throw ApiException(localizations.errorUserNotAuthenticated, code: 'NO_USER');
        }
        final catalog = PluginCatalog(PluginClient(pluginOwner), langCode);
        try {
          await catalog.refreshAccounts();
          final expected = jsonDecode(retryPlugins) as Map<String, dynamic>;
          implicit = expected.values.any((v) => v is Map && v['implicit'] == true);
          selectedPlugins = catalog.installed.values.where((p) =>
              p.connected && (expected[p.slug] is Map ? expected[p.slug]['account'] : expected[p.slug]) == p.account && p.permission != 'off').toList();
          if (selectedPlugins.length != expected.length) {
            throw ApiException(localizations.pluginsPermission, code: 'PERMISSION_DENIED');
          }
        } finally {
          catalog.dispose();
        }
      }
      final hasVisualContent = (await Future.wait(
        currentAttachmentPaths.map(Utils.isImageAttachmentPath),
      )).contains(true);
      final hasInternet = selectedModelIsServerSide ||
          await InternetConnection().hasInternetAccess;
      if (_conversationProvider.conversationID != startingConversation ||
          !context.mounted ||
          (retryUserMessage != null &&
              !_conversationProvider.messages.contains(retryUserMessage))) {
        return false;
      }
      if (startingConversation != null &&
          _activeSendConversations.contains(startingConversation)) {
        return false;
      }
      final route = _routeTurn(
        apiModelIdForSend: apiModelIdForSend,
        originalUiModelId: originalUiModelId,
        selectedModelIsServerSide: selectedModelIsServerSide,
        creditsManager: creditsManager,
        sessionProvider: sessionProvider,
        localizations: localizations,
        activeMode: activeMode,
        text: text,
        currentAttachmentPaths: currentAttachmentPaths,
        langCode: langCode,
        hasVisualContent: hasVisualContent,
        hasInternet: hasInternet,
        localState: localState,
        errorMessage: errorMessage,
      );
      apiModelIdForSend = route.api;
      originalUiModelId = route.ui;

      targetModelIdForSend = apiModelIdForSend;

      final isAutoRouter = apiModelIdForSend == 'cortex/auto';
      final isServerSide =
          isAutoRouter ||
          Utils.isServerSideModel(
            apiModelIdForSend,
            langCode: langCode,
            modelService: _modelService,
          );
      targetIsServerSide = isServerSide;

      final selectedModelForSnapshot = _modelService.getPreciseModelData(
        originalUiModelId,
        langCode: langCode,
      );
      final modelTitleForStorage = selectedModelForSnapshot.displayTitle;
      final modelImagePathForStorage = _modelService.getModelImagePath(
        selectedModelForSnapshot,
      );

      // Reachability probes can fail while Fulcrum is available. Use the
      // actual request to distinguish HTTP errors from a lost connection.
      // Optimistic UI Message
      final userMessage = Message(
        id: retryUserMessage?.id ?? _uuid.v4(),
        text: displayText,
        inputMode: activeMode.name,
        retryPlugins: retryPlugins,
        isUserMessage: true,
        attachmentPaths: currentAttachmentPaths,
        isAttachmentUploading: currentAttachmentPaths.isNotEmpty,
        model: originalUiModelId,
        isVisible: !isHidden,
      );

      // Determine conversation ID for this send operation.
      // This is critical for background task tracking.
      targetConvId = _conversationProvider.conversationID;

      // Autonomous Flow turns are assistant-only continuations. A blank chat
      // still follows normal lazy creation: Flow cannot create an empty chat
      // without a committed user turn.
      if (flowParticipantTurn && targetConvId == null) {
        debugPrint('[SendService] Dropping Flow turn without a conversation.');
        return false;
      }

      int aiMessageIndex = -1;
      if (isRegenerate && regenerateAiIndex != null) {
        aiMessageIndex = regenerateAiIndex;
      } else if (!flowParticipantTurn) {
        if (targetConvId == null) {
          final newConvId = chatId(_uuid.v4(),flux:flux);
          targetConvId = newConvId;
          if (!isHidden) _inputProvider.adoptSkill(newConvId);
          final defaultTitle = initialChatTitle(displayText);
          final modelForStorage = originalUiModelId;

          if (flux || (isHidden && !flowParticipantTurn)) {
            _conversationProvider.startEphemeralSession(
              newConvId,
              modelForStorage,
              userMessage,
              title: isHidden ? localizations.flowMode : null,
            );
          } else {
            await _conversationProvider.startNewConversationSession(
              newConvId,
              defaultTitle,
              modelForStorage,
              userMessage,
              modelTitleForStorage: modelTitleForStorage,
              modelImagePathForStorage: modelImagePathForStorage,
            );

            receiveMediaTitle = _startTitleGeneration(
              newConvId: newConvId,
              defaultTitle: defaultTitle,
              text: text,
              currentAttachmentPaths: currentAttachmentPaths,
              isServerSide: isServerSide,
              hasInternet: hasInternet,
              langCode: langCode,
            );
          }
        } else {
          _conversationProvider.appendMessageToConversation(userMessage);
        }
        aiMessageIndex = _conversationProvider.messages.length - 1;
        // [VoiceLoop] boundary evidence (debug-only): the user bubble exists
        // in the conversation — the boundary right before the AI request.
        if (kDebugMode &&
            (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive)) {
          debugPrint('[SendService] user message inserted');
        }
      }

      if (flowParticipantTurn) {
        aiMessageIndex = _conversationProvider.appendAssistantThinking(
          model: apiModelIdForSend,
          flowParticipant: flowParticipant ?? FlowParticipant.blue.key,
        );
      } else if (flowParticipant != null &&
          aiMessageIndex >= 0 &&
          aiMessageIndex < _conversationProvider.messages.length) {
        // The thinking placeholder represents the assistant response, so its
        // model and participant metadata must be attached before streaming.
        final placeholder = _conversationProvider.messages[aiMessageIndex];
        _conversationProvider.updateMessageAtIndex(
          aiMessageIndex,
          placeholder.copyWith(
            model: apiModelIdForSend,
            flowParticipant: flowParticipant,
          ),
        );
      }
      targetAiMessageIndex = aiMessageIndex;

      if (targetConvId != null) _activeSendConversations.add(targetConvId);
      if (targetConvId != null && isServerSide) {
        _backgroundTaskService.markActive(targetConvId);
      }

      if (retryUserMessage == null && !isRegenerate) {
        _inputProvider.clearAttachments();
      }

      _extractMemory(
        onUpdated: () {
          if (!context.mounted) return;
          IntrovertNotificationService.show(
            context,
            langCode == 'tr' ? 'Hafıza güncellendi' : 'Memory updated',
            type: NotificationType.memoryUpdated,
          );
        },
        text: text,
        langCode: langCode,
        originChat: targetConvId,
        isServerSide: isServerSide,
        isHidden: isHidden,
      );

      // 5. EXECUTION ROUTING

      _traceMedia(currentAttachmentPaths, apiModelIdForSend,
          isAutoRouter, isServerSide, generationTarget);
      final firewallVerdict = _checkPrompt(text, isContinue, localizations);

      if (!isServerSide) {
        // Offline Flow
        if (_offlineModerator.isPromptAcceptable(textForApi)) {
          await _offlineService.sendMessage(
            textForApi,
            currentAttachmentPaths.firstOrNull,
            activeMode,
            currentAttachmentPaths,
            _inputProvider.ragEnabled,
            _inputProvider.ragDocumentIds,
            targetConvId,
            localizations.requestFailed,
            skill,
            journey,
          );
          nativePending = journey.sent;
        } else {
          throw ApiException(localizations.errorPromptFlagged);
        }
      } else {
        // Server Flow (with Tool Loop & featureReasoning)
        final String convId = targetConvId!;
        final turnOwner = pluginOwner;
        final pluginTurn =
            turnOwner == null ||
                (isRegenerate && retryUserMessage == null) ||
                isContinue ||
                flowMode ||
                isHidden ||
                _inputProvider.isVoiceModeActive
            ? null
            : PluginTurn(
                PluginClient(turnOwner),
                selectedPlugins,
                () =>
                    context.mounted &&
                    !_isAppInBackground() &&
                    _apiService.cancelEpoch == cancelEpoch &&
                    _isConversationActive(convId) &&
                    _conversationProvider.isWaitingForResponse &&
                    !_conversationProvider.wasResponseStopped &&
                    !_inputProvider.isVoiceModeActive &&
                    !_voiceService.isFlowActive,
                (plugin, tool, args, active) =>
                    confirmPluginAction(context, plugin, tool, args, active, uid: turnOwner),
                implicit: implicit,
              );
        apiModelIdForSend = await _executeServerTurn(
          journey: journey,
          requestedModel: apiModelIdForSend,
          convId: convId,
          pluginTurn: pluginTurn,
          sessionProvider: sessionProvider,
          localizations: localizations,
          userMessage: userMessage,
          retryUserMessage: retryUserMessage,
          aiMessageIndex: aiMessageIndex,
          textForApi: textForApi,
          langCode: langCode,
          currentAttachmentPaths: currentAttachmentPaths,
          generationTarget: generationTarget,
          flowParticipant: flowParticipant,
          flowParticipantTurn: flowParticipantTurn,
          flowMode: flowMode,
          isContinue: isContinue,
          enableThinkingMode: enableThinkingMode,
          webSearchRequested: webSearchRequested,
          cancelEpoch: cancelEpoch,
          activeMode: activeMode,
          skill: skill,
          firewallVerdict: firewallVerdict,
          receiveMediaTitle: receiveMediaTitle,
          onFallback: (model) => targetModelIdForSend = model,
        );

        final redirect = _prepareImageRedirect(
          convId,
          aiMessageIndex,
          text,
          localizations,
        );
        if (redirect != null) {
          if (!context.mounted) return false;
          journey.finish('response_redirected');
          await sendMessage(
            messageText: redirect.prompt,
            context: context,
            localizations: localizations,
            overrideModelId: redirect.modelId,
            isRegenerate: false,
          );
          return true;
        }

        if (_apiService.cancelEpoch != cancelEpoch &&
            _isConversationActive(convId) && _conversationProvider.wasResponseStopped) {
          journey.finish('response_cancelled');
        } else if (_backgroundTaskService.isTruncated(convId)) {
          journey.finish('response_incomplete');
        } else {
          journey.finish('successful_answer');
        }

        if (_inputProvider.isVoiceModeActive && _isConversationActive(convId)) {
          _voiceService.onAiResponseFinished();
        }
      }

      // 6. ANALYTICS & HISTORY
      if (!isAutoRouter) {
        ChatStorageService.addRecentModel(
          apiModelIdForSend,
          langCode: langCode,
          modelService: _modelService,
        ).ignore();
      }

      _recordSuccessfulTurn(
        isServerSide: isServerSide,
        currentAttachmentPaths: currentAttachmentPaths,
        offerReminder: !isRegenerate && !isContinue && !isHidden &&
            !flowParticipantTurn && currentAttachmentPaths.isEmpty,
        canPrompt: !isRegenerate && !isHidden && !flowParticipantTurn,
        onReminder: () {
          if (context.mounted && !isFluxId(targetConvId)) {
            ExamReminderSuggestion.offer(context, text,
                study: isServerSide && journey.succeeded &&
                    journey.kind == 'new' && _conversationProvider.conversationID == targetConvId);
          }
        },
        onPrompt: () {
          if (context.mounted) _requestNotificationPermission(context);
        },
      );

      // Mark background task complete and send notification if needed.
      if (targetConvId != null &&
          targetIsServerSide &&
          (!_isConversationActive(targetConvId) || _isAppInBackground()) &&
          _backgroundTaskService.isActive(targetConvId)) {
        final chatTitle = await _getChatTitleForNotification(targetConvId);
        _backgroundTaskService.markComplete(targetConvId);
        if (!isFluxId(targetConvId)) {
          _sendBackgroundCompletionNotification(
            notificationOwner,
            targetConvId,
            chatTitle,
            localizations,
          );
        }
      }

      return true;
    } catch (e) {
      if (e is UserCancelledException) {
        journey.finish('response_cancelled');
        return false;
      }
      final reason = e is ApiException && e.code == 'EMPTY_RESPONSE'
          ? 'empty' : e is TimeoutException ? 'timeout' :
          e is ApiException && e.code == 'NO_USER' ? 'auth' : 'other';
      journey.finish(journey.sent ? 'response_failed' : 'send_blocked', reason);

      // CRITICAL: Only show error in UI if the user is still on this chat.
      // Otherwise the error message would corrupt a completely different chat!
      if (targetConvId == null || _isConversationActive(targetConvId)) {
        _handleSendError(
          e,
          isRegenerate,
          targetAiMessageIndex ?? regenerateAiIndex,
          localizations,
          failedUserText: displayText,
          failedAttachmentPaths: currentAttachmentPaths,
          failedMode: activeMode.name,
          failedPlugins: retryPlugins,
          failedModel: overrideModelId ?? (sessionProvider.isDynamicChat
              ? 'cortex/auto' : sessionProvider.modelId),
          generationTarget: generationTarget,
          langCode: langCode,
        );
      } else {
        if (targetAiMessageIndex != null) {
          await _backgroundWriter.fail(
            targetConvId,
            targetAiMessageIndex,
            targetModelIdForSend,
            e,
            localizations,
          );
        }
        debugPrint(
          '[SendService] Background error for $targetConvId (suppressed)',
        );
      }
      return false;
    } finally {
      if (!nativePending) journey.finish('send_blocked', 'guard');
      _retryTimer?.cancel();
      if (targetConvId != null) {
        _activeSendConversations.remove(targetConvId);
        _backgroundTaskService.markComplete(targetConvId);
      }
    }
  }
}
