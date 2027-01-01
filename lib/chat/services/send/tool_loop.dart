part of '../send.dart';

extension _SendToolLoop on SendService {
  Future<void> _runToolLoop({
    required String turnId,
    required bool webSearchRequested,
    required PluginTurn? pluginTurn,
    required int pluginCancelEpoch,
    required String modelId,
    required AppLocalizations localizations,
    required int aiMessageIndex,
    required String langCode,
    required String targetConvId,
    required String? generationTarget,
    required Function(String)? onTitleReceived,
    required ChatInputMode activeMode,
    required String? skill,
    required bool flowMode,
    required String? flowParticipant,
    required int memorySession,
    required ModelEntity modelData,
    required bool isPremium,
    required bool isCharacterModel,
    required bool enablefeatureReasoning,
    required List<Map<String, dynamic>> contextMessages,
    required bool ragActive,
    required void Function(bool active) setWebSearchActive,
    required void Function(String name, {ActivityState state}) setToolActivity,
    required void Function() nextStep,
    required void Function(
      String chunk, {
      bool sendToVoice,
      bool scrollIfNeeded,
      bool flushImmediately,
    }) appendStreamChunk,
  }) async {
    // Loop Variables
    bool shouldContinue = true;
    int loopCount = 0;
    const int maxLoops = 5; // Safety break

    // State for managing featureReasoning block - OUTSIDE loop to persist across iterations
    // enablefeatureReasoning is already defined above when building context
    bool isfeatureReasoningBlockActive = false;
    // FIREWALL output guard: once the reply shows the model accepted a
    // jailbreak, the rest of the stream is dropped and a notice is shown.
    final FirewallOutputGuard outputGuard = FirewallOutputGuard();
    bool hasEverHadfeatureReasoning =
        false; // Track if we've seen any featureReasoning

    // --- THE LOOP ---
    while (shouldContinue && loopCount < maxLoops) {
      shouldContinue = false; // Stop unless tools are called
      loopCount++;

      List<dynamic> turnToolCalls = [];
      var interrupted = false;
      final turnText = StringBuffer();
      var offeredPlugins = <Map<String, dynamic>>[];
      if (pluginTurn != null &&
          (!pluginTurn.api.current ||
              _apiService.cancelEpoch != pluginCancelEpoch)) {
        throw UserCancelledException();
      }

      // Handler Functions (defined here to capture scope)

      void onfeatureReasoning(String featureReasoningText) {
        if (_conversationProvider.wasResponseStopped &&
            _isConversationActive(targetConvId)) {
          return;
        }

        // If this is the START of a featureReasoning block, open the tag
        if (!isfeatureReasoningBlockActive) {
          // If we had featureReasoning before and closed it, we're continuing - add separator
          if (hasEverHadfeatureReasoning) {
            appendStreamChunk("\n\n");
          }
          appendStreamChunk("<think>");
          isfeatureReasoningBlockActive = true;
          hasEverHadfeatureReasoning = true;
        }

        // Ensure we don't double-append headers or newlines. Just the raw text.
        appendStreamChunk(featureReasoningText);
      }

      void onTextChunk(String text) {
        if (_conversationProvider.wasResponseStopped &&
            _isConversationActive(targetConvId)) {
          return;
        }
        if (text.isEmpty) return; // Ignore empty keep-alive chunks

        // If we were reasoning and now switched to actual content, close the tag.
        if (isfeatureReasoningBlockActive) {
          appendStreamChunk("</think>");
          isfeatureReasoningBlockActive = false;
        }

        _clearPendingMediaState(targetConvId, aiMessageIndex);

        if (outputGuard.tripped) return;
        if (outputGuard.feed(text)) {
          debugPrint('[PromptFirewall] Online output guard stopped a reply.');
          appendStreamChunk(
            PromptFirewall.outputStoppedNotice,
            flushImmediately: true,
          );
          return;
        }

        turnText.write(text);
        appendStreamChunk(text, sendToVoice: true, scrollIfNeeded: true);
      }

      Future<void> onImageReceived(String url) => _receiveMedia(
        _GeneratedMedia.image, url, targetConvId, aiMessageIndex, modelId,
      );
      Future<void> onAudioReceived(String url) => _receiveMedia(
        _GeneratedMedia.audio, url, targetConvId, aiMessageIndex, modelId,
      );
      Future<void> onVideoReceived(String url) => _receiveMedia(
        _GeneratedMedia.video, url, targetConvId, aiMessageIndex, modelId,
      );
      void onMediaGenerating(String type) =>
          _markMediaGenerating(type, targetConvId, aiMessageIndex, modelId);

      // Start the same card before the provider accepts the job. The
      // later SSE acknowledgement keeps its stable key and animation.
      if (generationTarget == 'video' || modelData.category == 'video') {
        onMediaGenerating('video');
      } else if (generationTarget == 'image') {
        onMediaGenerating('image');
      } else if (generationTarget == 'audio' || generationTarget == 'music' ||
          modelData.category == 'audio') {
        onMediaGenerating('audio');
      }

      // Execute Request
      if (isCharacterModel && pluginTurn == null && !webSearchRequested) {
        // Characters typically don't use tools in this architecture yet
        final characterBaseModel = _characterRouter.resolve(
          characterModel: modelData,
          langCode: langCode,
        );

        await _apiService.getCharacterResponse(
          turnKey: '$turnId:$loopCount',
          userInput: "",
          // Already in context
          context: contextMessages,
          characterId: modelId,
          baseModelId: characterBaseModel.id,
          source: characterBaseModel.source,
          isPremium: isPremium,
          enablefeatureReasoning: enablefeatureReasoning,
          localizations: localizations,
          onTextChunk: onTextChunk,
          onfeatureReasoning: onfeatureReasoning,
          onImageReceived: onImageReceived,
          onVideoReceived: onVideoReceived,
          onAudioReceived: onAudioReceived,
          onMediaGenerating: onMediaGenerating,
          onTitleReceived: loopCount == 1 ? onTitleReceived : null,
          flowMode: flowMode,
        );
        // Characters exit loop immediately
        shouldContinue = false;
      } else {
        // Standard Models (Support Tools)
        final isMediaModel =
            generationTarget != null ||
            modelData.category == 'image' ||
            modelData.category == 'video' ||
            modelData.category == 'audio';

        // --- [PROMPT OPTIMIZATION FOR IMAGE GENERATION] ---
        if (modelData.category == 'image' && contextMessages.isNotEmpty) {
          final lastMsg = contextMessages.last;
          if (lastMsg['role'] == 'user') {
            String? originalText;
            final content = lastMsg['content'];
            if (content is String) {
              originalText = content;
            } else if (content is List) {
              final textBlock = content.firstWhere(
                (b) => b is Map && b['type'] == 'text',
                orElse: () => null,
              );
              if (textBlock != null) originalText = textBlock['text'];
            }

            if (originalText != null && originalText.isNotEmpty) {
              // Optimize to English using the cheap pipeline
              onMediaGenerating('image');
              final optimizedPrompt = await _apiService.optimizeImagePrompt(
                originalText,
              );
              if (optimizedPrompt != null && optimizedPrompt.isNotEmpty) {
                debugPrint('[SendService] prompt optimized');

                if (content is String) {
                  contextMessages.last['content'] = optimizedPrompt;
                } else if (content is List) {
                  for (var i = 0; i < content.length; i++) {
                    if (content[i] is Map && content[i]['type'] == 'text') {
                      content[i]['text'] = optimizedPrompt;
                      break;
                    }
                  }
                }
              }
            }
          }
        }
        // --------------------------------------------------

        // Fulcrum selects a hosted search provider with function support
        // when the same request carries explicitly selected applications.
        final enableWebSearch = !isMediaModel && webSearchRequested;
        if (enableWebSearch) {
          setWebSearchActive(true);
        }
        final flowInstruction = flowParticipant == null
            ? null
            : 'You are the ${FlowParticipantMetadata.fromKey(flowParticipant)?.displayName ?? flowParticipant} participant in a live Cortex Flow roundtable. Other AI participants and the human share this conversation. Respond to the conversation so far, build on or respectfully challenge previous participants, do not impersonate them, and keep this turn concise and natural for spoken audio.';
        // FIREWALL: custom instructions and memory are user-editable but
        // land in the backend's system prompt, so they must pass the
        // stricter system-slot bar; unsafe entries are not sent.
        if (memorySession != _userMemoryProvider.generation) {
          throw StateError('Session changed');
        }
        final String? safeCustomInstruction =
            PromptFirewall.sanitizeCustomInstruction(
              _userMemoryProvider.customInstruction,
            );
        if (safeCustomInstruction != _userMemoryProvider.customInstruction) {
          debugPrint('[PromptFirewall] custom instruction withheld.');
        }
        final safeMemoryItems = PromptFirewall.sanitizeMemoryItems(
          _userMemoryProvider.memoryList,
        );
        final delegatedInstruction =
            [
                  safeCustomInstruction,
                  for (final hint in _userMemoryProvider.profileHints)
                    PromptFirewall.sanitizeCustomInstruction(hint),
                  PromptFirewall.sanitizeCustomInstruction(
                    Preferences.instance.instruction,
                  ),
                  flowInstruction,
                  if (!isMediaModel && skillsFitModel(modelData))
                    PromptFirewall.sanitizeCustomInstruction(skill),
                  if (pluginTurn != null && loopCount < maxLoops)
                    pluginTurn.routingHint,
                ]
                .whereType<String>()
                .where((value) => value.trim().isNotEmpty)
                .join('\n\n');

        if (pluginTurn != null && !isMediaModel && loopCount < maxLoops) {
          if (loopCount == 1 && pluginTurn.live && pluginTurn.apps.length == 1) {
            setToolActivity(PluginTurn.discover);
            final discovery = await pluginTurn.prepare();
            if (!pluginTurn.live) {
              setToolActivity('');
              throw UserCancelledException();
            }
            setToolActivity(PluginTurn.discover,
                state: ChatActivity.result(PluginTurn.discover, discovery));
            nextStep();
          }
          offeredPlugins = pluginTurn.definitions;
        }
        if (pluginTurn != null && loopCount < maxLoops && offeredPlugins.isEmpty) {
          if (!pluginTurn.live) throw UserCancelledException();
          throw ApiException(localizations.pluginsPermission, code: 'PLUGIN_UNAVAILABLE');
        }
        final toolModel = isCharacterModel
            ? _characterRouter.resolve(characterModel: modelData, langCode: langCode)
            : null;
        await _apiService.getOnlineModelResponse(
          turnKey: '$turnId:$loopCount',
          pluginTools: offeredPlugins,
          modelId: toolModel?.id ?? modelId,
          isPremium: isPremium,
          userInput: "",
          // Already in context
          context: contextMessages,
          source: toolModel?.source ?? modelData.source,
          localizations: localizations,
          langCode: langCode,
          customInstruction: delegatedInstruction.isEmpty
              ? null
              : delegatedInstruction,
          userMemory: isFluxId(targetConvId) ? null : safeMemoryItems.join('\n'),
          characterRole: modelData.role,
          voiceMode: _inputProvider.isVoiceModeActive,
          featureMode: activeMode == ChatInputMode.study
              ? 'study'
              : activeMode == ChatInputMode.quiz
              ? 'quiz'
              : null,
          enablefeatureReasoning: enablefeatureReasoning,
          enableWebSearch: enableWebSearch,
          enableRag: ragActive,
          generationTarget: generationTarget,
          useTools: !isMediaModel && !_voiceService.isFlowActive && loopCount < maxLoops,
          // Disable tools in Flow Mode
          flowMode: flowMode,
          onTextChunk: onTextChunk,
          onfeatureReasoning: onfeatureReasoning,
          onImageReceived: onImageReceived,
          onVideoReceived: onVideoReceived,
          onAudioReceived: onAudioReceived,
          onMediaGenerating: onMediaGenerating,
          onTitleReceived: loopCount == 1 ? onTitleReceived : null,
          // Capture Tools
          onToolCall: (tools) {
            turnToolCalls = tools;
          },
          // Live tool announcement: surface tool activity on the AI message
          // while the stream is still running, not only after stream end.
          onToolActivity: (name) {
            setToolActivity(name);
          },
          // Explicit completion contract: record the server's truncation
          // verdict for this conversation so finalization can mark the
          // message instead of persisting a cut-short response as complete.
          onStreamDone: (truncated) {
            interrupted = truncated;
            _backgroundTaskService.setTruncated(targetConvId, truncated);
          },
          onCitations: (citations) {
            setWebSearchActive(false);
            if (_isConversationActive(targetConvId)) {
              _conversationProvider.updateLastBotMessageSources(citations);
            }
          },
          onWebSearchActive: setWebSearchActive,
          onResponseModel: (id) {
            _backgroundTaskService.setResponseModel(targetConvId, id);
            if (!_isConversationActive(targetConvId)) return;
            _conversationProvider.flushStreamUpdates();
            final messages = _conversationProvider.messages;
            if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;
            final reply = messages[aiMessageIndex];
            if (!reply.isUserMessage) {
              _conversationProvider.updateMessageAtIndex(
                aiMessageIndex, reply.copyWith(model: id),
              );
            }
          },
          onServerFallback: () {
            if (!_isConversationActive(targetConvId)) return;
            final messages = _conversationProvider.messages;
            if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;
            final message = messages[aiMessageIndex];
            if (!message.isServerFallback) {
              _conversationProvider.updateMessageAtIndex(
                aiMessageIndex,
                message.copyWith(isServerFallback: true),
              );
            }
          },
        );
      }

      // Post-Response: Check for Tools. A reply stopped by the output guard
      // never executes the tool calls it requested.
      if (turnToolCalls.isNotEmpty &&
          (interrupted || outputGuard.tripped || loopCount >= maxLoops ||
           generationTarget != null || _voiceService.isFlowActive)) {
        setToolActivity('');
        _backgroundTaskService.setTruncated(targetConvId, true);
        break;
      }
      if (turnToolCalls.isNotEmpty) {
        shouldContinue = true; // We need to loop again to send results

        // Close reasoning block before tool execution if it's still open.
        if (isfeatureReasoningBlockActive) {
          appendStreamChunk("</think>");
          isfeatureReasoningBlockActive = false;
        }

        if (turnText.isNotEmpty) appendStreamChunk("\n\n");
        // 1. Add Assistant Request to History
        contextMessages.add({
          "role": "assistant",
          "content": turnText.toString(),
          "tool_calls": turnToolCalls,
        });

        // 2. Execute Tools & Add Results
        for (var call in turnToolCalls) {
          final String callId = (call['id'] ?? '').toString();
          final function = call['function'];
          final String name = function is Map
              ? (function['name'] ?? 'tool').toString()
              : 'tool';
          final String argsStr = function is Map
              ? (function['arguments'] ?? '{}').toString()
              : '{}';

          if (_apiService.cancelEpoch != pluginCancelEpoch ||
              (_isConversationActive(targetConvId) && _conversationProvider.wasResponseStopped)) {
            throw UserCancelledException();
          }
          setToolActivity(name);

          String result;
          final tool = ToolRegistry.getTool(name);

          if (name.startsWith('cortex_plugin_')) {
            // A partial SSE frame, unsolicited name or a guessed action from
            // the same batch as discovery must never reach the provider.
            final offered = offeredPlugins.any(
              (t) => t['function']['name'] == name,
            );
            result =
                !offered || interrupted || pluginTurn == null || callId.isEmpty
                ? PluginTurn.stopped
                : await pluginTurn.call(name, argsStr);
            if (pluginTurn != null &&
                (!pluginTurn.api.current ||
                    _apiService.cancelEpoch != pluginCancelEpoch)) {
              throw UserCancelledException();
            }
          } else if (tool != null) {
            try {
              final args = jsonDecode(argsStr);
              // Execute tool
              result = name == 'read_document'
                  ? await tool.function(args).timeout(const Duration(seconds: 30))
                  : await tool.function(args);

              final output = parseToolOutput(result);
              final marker = output.marker;
              if (marker != null) {
                appendStreamChunk(marker, flushImmediately: true);
                result = output.contextText;
              }
            } catch (e) {
              result = "Error executing tool '$name'";
            }
          } else {
            result = "Tool not found.";
          }

          setToolActivity(name, state: ChatActivity.result(name, result));
          nextStep();

          // Add Tool Result to History. FIREWALL: tool output (documents,
          // web content) is untrusted third-party data.
          contextMessages.add({
            "role": "tool",
            "tool_call_id": callId,
            "name": name,
            "content": PromptFirewall.guardUntrustedContent(
              result,
              source: 'Tool output',
            ),
          });
        }
      }
    }

    // Ensure reasoning block is closed at the end of all iterations.
    if (isfeatureReasoningBlockActive) {
      appendStreamChunk("</think>");
      isfeatureReasoningBlockActive = false;
    }
  }
}
