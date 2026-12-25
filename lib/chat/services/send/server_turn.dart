part of '../send.dart';

extension _ServerTurn on SendService {
  /// Builds the RAG context block for the current message, or returns null
  /// when RAG is not active or nothing relevant was found.
  Future<String?> _buildRagContext({
    required String queryText,
    required List<String> attachmentPaths,
  }) {
    return _ragChat.buildContext(
      queryText: queryText,
      toggleEnabled: _inputProvider.ragEnabled,
      toggleDocumentIds: _inputProvider.ragDocumentIds,
      attachmentPaths: attachmentPaths,
    );
  }

  /// Manages the full conversation loop:
  /// 1. Sends Request
  /// 2. Streams Text/featureReasoning
  /// 3. Captures Tool Calls
  /// 4. Executes Tools
  /// 5. Loops back to step 1 if tools were used.
  Future<void> _sendServerSideMessageWithLoop({
    required String turnId,
    required String initialText,
    PluginTurn? pluginTurn,
    required int pluginCancelEpoch,
    required String modelId,
    required List<String> attachments,
    required AppLocalizations localizations,
    required int aiMessageIndex,
    required String langCode,
    required bool enableThinkingMode,
    required String targetConvId,
    String? generationTarget,
    Function(String)? onTitleReceived,
    required ChatInputMode activeMode,
    bool flowMode = false,
    bool isContinue = false,
    String? continuationPartial,
    String? flowParticipant,
    bool hardenUserTurn = false,
    bool assistantOnly = false,
  }) async {
    final memorySession = _userMemoryProvider.generation;
    // [VoiceLoop] boundary evidence (debug-only): the chat request left the
    // client for the model.
    if (kDebugMode &&
        (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive)) {
      debugPrint('[ChatRequest] started model=$modelId continue=$isContinue');
    }

    final ModelEntity modelData = _modelService.getPreciseModelData(
      modelId,
      langCode: langCode,
    );
    final bool isPremium = modelData.isPremium;

    final bool isCharacterModel = CharacterRouter.isCharacterModel(modelData, modelId);

    // Use the enableThinkingMode passed from sendMessage (captured before clearAllInput)
    final bool enablefeatureReasoning = enableThinkingMode;

    // 1. Build Base Context (History)
    List<Map<String, dynamic>> contextMessages = await _contextService
        .buildContextMessages(
          // CONTINUATION: the trigger user turn must STAY in history (the model
          // resumes the answer it gave to it). The partial answer itself is
          // appended manually below — it is marked `isThinking` for the UI and
          // therefore excluded from the provider history.
          includeLastUser: isContinue || assistantOnly,
          includePastConversationRecall: !isContinue,
          targetModelId: modelId,
          langCode: langCode,
          isCharacterModel: isCharacterModel,
          preserveFlowHistory: flowMode,
        );

    // FIREWALL: a jailbreak that slipped into an earlier turn (or a reply
    // that accepted one) must not keep steering the model.
    final bool historyHardening = PromptFirewall.historyNeedsHardening(
      contextMessages,
    );
    contextMessages = PromptFirewall.sanitizeHistory(contextMessages);

    // 2. Add Current User Message to Context (Manual Construction)
    // We do this manually because attachments need to be processed into base64 blocks
    final List<Map<String, dynamic>> userContent = [];

    // RAG (Document Chat): retrieve relevant passages for this message and
    // prepend them as reference material. PII-safe before going online.
    final String? ragContext = isContinue
        ? null // Continuation: no new document query — the original turn's RAG material is already in history.
        : await _buildRagContext(
            queryText: initialText,
            attachmentPaths: attachments,
          );
    final bool ragActive = ragContext != null && ragContext.isNotEmpty;

    String combinedText = "";
    if (ragActive) {
      // FIREWALL: document excerpts are third-party data (indirect prompt
      // injection): fenced when suspicious, withheld when malicious.
      final safeContext = PromptFirewall.guardUntrustedContent(
        LocalPiiRedactionFilter.redact(ragContext),
        source: 'Document excerpt',
      );
      if (safeContext.isNotEmpty) {
        combinedText += "$safeContext\n\n";
      }
    }

    if (initialText.isNotEmpty) {
      combinedText += (hardenUserTurn || historyHardening)
          ? PromptFirewall.hardenUserText(initialText)
          : initialText;
    }

    if (combinedText.isNotEmpty) {
      userContent.add({"type": "text", "text": combinedText.trim()});
    }
    for (var path in attachments) {
      final block = await Utils.processAttachment(path);
      if (block == null) {
        throw ApiException(localizations.spaceUnavailable,
            code: 'ATTACHMENT_UNAVAILABLE');
      }
      // FIREWALL: inlined text files are untrusted as well.
      if (block["type"] == "text" &&
          block["text"] is String &&
          !block.containsKey("_document")) {
        block["text"] = PromptFirewall.guardUntrustedContent(
          block["text"] as String,
          source: 'Attached file',
        );
      }
      userContent.add(block);
    }

    // CONTINUATION: append the partial answer as the assistant turn the model
    // must resume from, BEFORE the instruction turn. The provider history
    // excludes it (it is marked `isThinking` for the streaming UI), so this
    // manual append is what keeps the model's resume anchored mid-sentence.
    // Continuation carries no attachment blocks — the original turn's media
    // is already in history and re-processing it here would double-send it.
    if (isContinue && continuationPartial != null) {
      contextMessages.add({
        "role": "assistant",
        "content": continuationPartial,
      });
    }

    // Extract documents for tool processing (PDF, XLSX, etc.)
    final documents = Utils.extractDocuments(userContent);
    if (documents.isNotEmpty) {
      ToolRegistry.setDocumentsContext(documents);
    }

    // Clean content blocks before sending to API (remove internal _document fields)
    final cleanedUserContent = Utils.cleanContentBlocks(userContent);

    if (cleanedUserContent.isNotEmpty) {
      contextMessages.add({"role": "user", "content": cleanedUserContent});
    }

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

    void setWebSearchActive(bool active) {
      _backgroundTaskService.setWebSearchActive(targetConvId, active);
      if (!_isConversationActive(targetConvId)) return;

      final messages = _conversationProvider.messages;
      if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

      final message = messages[aiMessageIndex];
      if (message.isWebSearchActive == active) return;

      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        message.copyWith(isWebSearchActive: active),
      );
    }

    // Store display metadata separately from markdown and model context.
    // Only settled rows persist. Repeated calls get distinct display IDs.
    final toolSteps = <String>[];
    var stepNumber = 0;
    int? stepOffset;
    void setToolActivity(String name, {ActivityState state = ActivityState.running}) {
      final completed = state != ActivityState.running && state != ActivityState.approval;
      final toolName = name.isEmpty ? '' : ChatActivity(
        pluginTurn?.activity(name) ?? name,
        state,
        id: '$turnId:$stepNumber',
        offset: stepOffset ??= Message(
          text: _backgroundTaskService.peekBuffer(targetConvId),
          isUserMessage: false,
        ).displayableText.length,
      ).encode();
      // Durable step recording happens BEFORE the active guard: completed
      // steps are facts about the turn and must survive the chat being
      // backgrounded and the in-memory message being replaced on re-entry.
      // They are merged into the persisted message at finalization —
      // in-memory-only tracking is what lost them on reopen (the DB write
      // only happens when the response finalizes).
      if (completed && toolName.isNotEmpty && !toolSteps.contains(toolName)) {
        toolSteps.add(toolName);
        _backgroundTaskService.addToolStep(targetConvId, toolName);
      }
      if (!_isConversationActive(targetConvId)) return;
      _conversationProvider.flushStreamUpdates();
      final messages = _conversationProvider.messages;
      if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

      final message = messages[aiMessageIndex];
      final active = completed ? '' : toolName;
      if (message.toolActivity == active &&
          listEquals(message.toolSteps, toolSteps)) {
        return;
      }
      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        message.copyWith(
          toolActivity: active,
          toolSteps: List<String>.unmodifiable(toolSteps),
        ),
      );
    }

    void appendStreamChunk(
      String chunk, {
      bool sendToVoice = false,
      bool scrollIfNeeded = false,
      bool flushImmediately = false,
    }) {
      if (chunk.isEmpty) return;
      if (sendToVoice) {
        setWebSearchActive(false);
      }

      // Keep the background buffer as the complete source of truth even while
      // this conversation is foregrounded. If the user leaves at any point,
      // final persistence still has the whole response, not only later chunks.
      _backgroundTaskService.appendChunk(targetConvId, chunk);

      if (_isConversationActive(targetConvId)) {
        _conversationProvider.appendToLastBotMessage(chunk);
        if (flushImmediately) {
          _conversationProvider.flushStreamUpdates();
        }
        if (sendToVoice && _inputProvider.isVoiceModeActive) {
          _voiceService.onAiStreamCallback(chunk);
        }
        if (scrollIfNeeded && _scrollService.isUserAtBottom()) {
          _scrollService.scrollToBottom(
            duration: const Duration(milliseconds: 50),
          );
        }
      }
    }

    pluginTurn?.onApproval = (name, waiting) => setToolActivity(name,
        state: waiting ? ActivityState.approval : ActivityState.running);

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
      if (isCharacterModel) {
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

        final enableWebSearch = !isMediaModel && _inputProvider.enableWebSearch;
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
            stepNumber++;
            stepOffset = null;
          }
          offeredPlugins = pluginTurn.definitions;
        }
        await _apiService.getOnlineModelResponse(
          turnKey: '$turnId:$loopCount',
          pluginTools: offeredPlugins,
          modelId: modelId,
          isPremium: isPremium,
          userInput: "",
          // Already in context
          context: contextMessages,
          source: modelData.source,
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
              result = await tool.function(args);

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
          stepNumber++;
          stepOffset = null;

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

    setToolActivity('');
    // Clear documents context after processing
    ToolRegistry.clearDocumentsContext();
    setWebSearchActive(false);

    // CRITICAL: The background buffer mirrors every chunk, including chunks
    // that arrived while this chat was foregrounded. This prevents a late tab
    // switch from making a completed response look empty and triggering retries.
    final bufferedResponseText = _backgroundTaskService.peekBuffer(
      targetConvId,
    );
    String finalResponseText = bufferedResponseText;
    bool hasGeneratedMedia = _backgroundTaskService
        .getMediaAttachments(targetConvId)
        .isNotEmpty;

    if (finalResponseText.isEmpty && _isConversationActive(targetConvId)) {
      final messages = _conversationProvider.messages;
      finalResponseText = messages.isNotEmpty ? messages.last.text : "";
      hasGeneratedMedia =
          messages.isNotEmpty && messages.last.attachmentPaths.isNotEmpty;
    }

    // Extract memory updates if any
    final memoryExp = RegExp(
      r'<memory[)>]?([\s\S]*?)(?:</memory[)>]?|$)',
      caseSensitive: false,
    );
    final memoryMatch = memoryExp.firstMatch(finalResponseText);
    if (!isFluxId(targetConvId) && memoryMatch != null &&
        _userMemoryProvider.automatic &&
        memorySession == _userMemoryProvider.generation) {
      final newMemory = memoryMatch.group(1)?.trim();
      if (newMemory != null && newMemory.isNotEmpty) {
        final lines = newMemory.split('\n').where((s) => s.trim().isNotEmpty);
        for (final line in lines) {
          if (memorySession != _userMemoryProvider.generation) break;
          if (PromptFirewall.inspect(line).action == FirewallAction.allow) {
            await _userMemoryProvider.addMemory(
              line,
              source: 'chat',
              chat: targetConvId,
            );
          }
        }
        // MEMORY LIFECYCLE LOG: UserMemoryProvider (SharedPreferences) is the
        // single authoritative memory store. It is persisted, rendered and
        // editable in Settings → Memory, and injected as `userMemory` into
        // every future request. The former duplicate write into the SQLite
        // `semantic_memories` table was removed: that store had no readers
        // (SemanticMemoryService.queryRelevantMemories had zero callers), so
        // it was effectively write-only dead weight.
        debugPrint(
          '[Memory] Lifecycle: extracted ${lines.length} fact(s) '
          'from a <memory> block -> UserMemoryProvider (persisted + '
          'injected into future prompts).',
        );
      }
    }

    // CHECK FOR EMPTY RESPONSE
    final cleanResponse = finalResponseText.replaceAll(memoryExp, '').trim();
    if (cleanResponse.isEmpty && !hasGeneratedMedia) {
      throw ApiException(
        generationTarget != null ? localizations.chatMediaFailed
            : pluginTurn != null ? localizations.chatServiceBusy
            : localizations.errorServer,
        code: 'EMPTY_RESPONSE',
      );
    }
  }
}
