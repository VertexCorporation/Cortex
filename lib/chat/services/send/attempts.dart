part of '../send.dart';

extension _SendAttempts on SendService {
  Future<String> _executeServerTurn({
    required TurnJourney journey,
    required String requestedModel,
    required String convId,
    required bool webSearchRequested,
    required PluginTurn? pluginTurn,
    required ChatSessionProvider sessionProvider,
    required AppLocalizations localizations,
    required Message userMessage,
    required Message? retryUserMessage,
    required int aiMessageIndex,
    required String textForApi,
    required String langCode,
    required List<String> currentAttachmentPaths,
    required String? generationTarget,
    required String? flowParticipant,
    required bool flowParticipantTurn,
    required bool flowMode,
    required bool isContinue,
    required bool enableThinkingMode,
    required int cancelEpoch,
    required ChatInputMode activeMode,
    required String? skill,
    required FirewallVerdict firewallVerdict,
    required Future<void> Function(String)? receiveMediaTitle,
    required void Function(String model) onFallback,
  }) async {
    var apiModelIdForSend = requestedModel;
    final String preFallbackModelId = apiModelIdForSend;
    int attempt = 0;
    bool success = false;
    String? dynamicFallbackNotice;
    bool hasTriedDynamicServerFallback =
        apiModelIdForSend == 'cortex/auto' ||
        apiModelIdForSend == 'dynamic';
    final triedMediaFallbackIds = <String>{apiModelIdForSend};

    // "Continue generating": the kept partial is part of THIS turn's
    // final text. Seed the background buffer with it so a completion
    // that finishes in the background persists partial + continuation
    // (the buffer is the source of truth for background finalization).
    if (isContinue) {
      final keptPartial =
          _conversationProvider.messages[aiMessageIndex].text;
      if (keptPartial.isNotEmpty) {
        _backgroundTaskService.seedBuffer(convId, keptPartial);
      }
    }

    Future<void> switchToDynamicFallback({
      String? notice,
      Object? reason,
    }) async {
      // A generation request must never silently become a text chat. Apart
      // from confusing users, that fallback made failed image requests
      // look like the model was refusing to create the image. Keep the
      // provider error visible so the failed generation can be diagnosed.
      if (generationTarget != null) {
        throw reason ??
            ApiException(
              localizations.requestFailed,
              code: 'MEDIA_GENERATION_FAILED',
            );
      }

      // An audio fallback may be TTS or sound effects. Preserve the
      // music contract and show the provider error rather than substitute.
      if (activeMode == ChatInputMode.musicGeneration) {
        throw reason ??
            ApiException(
              localizations.musicGenerationUnavailable,
              code: 'MUSIC_MODEL_UNAVAILABLE',
            );
      }
      debugPrint(
        "SendService: Server fallback triggered. Model '$apiModelIdForSend' failed${reason == null ? '' : ' ($reason)'}. Retrying with dynamic chat...",
      );

      dynamicFallbackNotice = notice;
      apiModelIdForSend = 'cortex/auto';
      onFallback(apiModelIdForSend);
      attempt = 0;
      hasTriedDynamicServerFallback = true;

      _clearPendingMediaState(convId, aiMessageIndex);

      if (isContinue) {
        // "Continue generating": keep the partial — the retry loop re-reads
        // it as the assistant turn and the seeded background buffer keeps
        // it in the finalization source. Only relabel the bubble so the
        // model attribution matches the dynamic answer's source.
        if (_isConversationActive(convId)) {
          final currentMsg = _conversationProvider.messages[aiMessageIndex];
          _conversationProvider.updateMessageAtIndex(
            aiMessageIndex,
            currentMsg.copyWith(model: 'cortex/auto'),
          );
        }
      } else {
        _backgroundTaskService.resetBuffer(convId);
        if (_isConversationActive(convId)) {
          _conversationProvider.fadeOutMessage(aiMessageIndex);
          await _delayed(const Duration(milliseconds: 300));
          _conversationProvider.prepareForRegeneration(
            aiMessageIndex,
            'cortex/auto',
          );
        }
      }
      await _delayed(const Duration(milliseconds: 100));
    }

    while (attempt < 3 && !success) {
      attempt++;
      try {
        final requestText = dynamicFallbackNotice == null
            ? textForApi
            : "$dynamicFallbackNotice\n\n$textForApi";
        journey.dispatch('online');
        await _sendServerSideMessageWithLoop(
          journey: journey,
          turnId: userMessage.id!,
          initialText: requestText,
          pluginTurn: pluginTurn,
          pluginCancelEpoch: cancelEpoch,
          modelId: apiModelIdForSend,
          attachments: currentAttachmentPaths,
          localizations: localizations,
          aiMessageIndex: aiMessageIndex,
          langCode: langCode,
          enableThinkingMode: enableThinkingMode,
          webSearchRequested: webSearchRequested,
          targetConvId: convId,
          generationTarget: generationTarget,
          flowParticipant: flowParticipant,
          onTitleReceived: attempt == 1 ? receiveMediaTitle : null,
          activeMode: activeMode,
          skill: skill,
          flowMode: flowMode,
          isContinue: isContinue,
          continuationPartial: isContinue
              ? _conversationProvider.messages[aiMessageIndex].text
              : null,
          hardenUserTurn: firewallVerdict.needsHardening,
          assistantOnly: flowParticipantTurn,
        );
        success = true;
      } catch (e) {
        if (e is UserCancelledException) rethrow;
        if (pluginTurn?.started == true) {
          throw ApiException(
            langCode == 'tr'
                ? 'Eklenti yanıtı tamamlanamadı. Tekrar denemeden önce bağlı uygulamadaki sonucu kontrol et.'
                : 'The plugin response was interrupted. Check the connected app before trying again.',
            code: 'PLUGIN_ACTION_STARTED',
          );
        }
        if (!canRepeatSend(
          e,
          hasAttachments: currentAttachmentPaths.isNotEmpty,
          isExplicitRetry: retryUserMessage != null,
        )) {
          rethrow;
        }
        if (e is ApiException && e.code == 'EMPTY_RESPONSE') {
          if (generationTarget != null || currentAttachmentPaths.isNotEmpty) {
            rethrow;
          }
          if (attempt >= 3) {
            if (!hasTriedDynamicServerFallback &&
                shouldFallbackServerErrorToDynamic(e, apiModelIdForSend)) {
              await switchToDynamicFallback(reason: e);
              continue;
            }
            rethrow;
          }
          debugPrint(
            "SendService: Empty response detected, retrying attempt $attempt...",
          );
          // Reset every live copy before retrying. The background buffer is
          // the source of truth even while the chat is foregrounded.
          // "Continue generating" retries keep the partial: the buffer is
          // seeded with it and the loop re-reads it as the assistant turn.
          if (!isContinue) {
            _backgroundTaskService.resetBuffer(convId);
            if (_isConversationActive(convId)) {
              final currentMsg =
                  _conversationProvider.messages[aiMessageIndex];
              _conversationProvider.updateMessageAtIndex(
                aiMessageIndex,
                currentMsg.copyWith(text: ""),
              );
            }
          }
          await _delayed(const Duration(milliseconds: 500));
        } else if (e is ApiException && (e.code ?? '').startsWith('FAL_')) {
          final failedModelId = apiModelIdForSend;
          final failedModel = _modelService.getPreciseModelData(
            failedModelId,
            langCode: langCode,
          );
          final hasImageAttachment = currentAttachmentPaths.any(
            _mediaRouter.isImageFile,
          );
          final canRetryImageToImage =
              hasImageAttachment &&
              _mediaRouter.isFalMediaModel(failedModel, 'image') &&
              failedModel.modalities['image'] != true;
          final imageToImageFallback = canRetryImageToImage
              ? _mediaRouter.findFalMediaModel(
                  langCode: langCode,
                  isUserSubscribed: sessionProvider.isUserSubscribed,
                  outputType: 'image',
                  requiredInputType: 'image',
                  excludeIds: triedMediaFallbackIds,
                )
              : null;

          if (imageToImageFallback != null) {
            debugPrint(
              "SendService: FAL text-to-image failed (${e.code}). Retrying with image-to-image model '${imageToImageFallback.id}'.",
            );

            apiModelIdForSend = imageToImageFallback.id;
            onFallback(apiModelIdForSend);
            triedMediaFallbackIds.add(imageToImageFallback.id);
            attempt = 0;
            dynamicFallbackNotice = null;

            _backgroundTaskService.resetBuffer(convId);
            _clearPendingMediaState(convId, aiMessageIndex);

            if (_isConversationActive(convId)) {
              _conversationProvider.fadeOutMessage(aiMessageIndex);
              await _delayed(const Duration(milliseconds: 300));
              _conversationProvider.prepareForRegeneration(
                aiMessageIndex,
                imageToImageFallback.id,
              );
            }
            await _delayed(const Duration(milliseconds: 100));
            continue;
          }

          if (hasTriedDynamicServerFallback &&
              (apiModelIdForSend == 'cortex/auto' ||
                  apiModelIdForSend == 'dynamic')) {
            rethrow;
          }

          debugPrint(
            "SendService: FAL error detected (${e.code}). Falling back to dynamic chat with localized notice...",
          );

          await switchToDynamicFallback(
            notice: _localizedFalFallbackMessage(e, localizations),
            reason: e,
          );
          continue;
        } else if (!hasTriedDynamicServerFallback &&
            shouldFallbackServerErrorToDynamic(e, apiModelIdForSend)) {
          await switchToDynamicFallback(reason: e);
          continue;
        } else {
          rethrow;
        }
      }
    }

    // Circuit breaker: if the original model failed and fallback succeeded,
    // remember the failure so we skip the failing model next time.
    if (preFallbackModelId != apiModelIdForSend &&
        preFallbackModelId != 'cortex/auto') {
      _circuitBreaker.recordFailure(preFallbackModelId);
      debugPrint(
        "SendService: Added '$preFallbackModelId' to circuit breaker.",
      );
    }

    // Only update UI provider if user is still on this conversation.
    if (_isConversationActive(convId)) {
      _syncActiveMessageFromBackgroundBuffer(
        convId,
        aiMessageIndex,
        apiModelIdForSend,
      );
      _applyStreamCompletionStatus(convId, aiMessageIndex);
      _conversationProvider.finishBotResponse(aiMessageIndex);
    } else {
      // Background: persist the final message to DB.
      await _backgroundWriter.complete(
        convId,
        aiMessageIndex,
        apiModelIdForSend,
      );
      if (_isConversationActive(convId)) {
        _syncActiveMessageFromBackgroundBuffer(
          convId,
          aiMessageIndex,
          apiModelIdForSend,
        );
        _applyStreamCompletionStatus(convId, aiMessageIndex);
        _conversationProvider.finishBotResponse(aiMessageIndex);
      }
    }
    return apiModelIdForSend;
  }
}
