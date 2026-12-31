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
    required TurnJourney journey,
    required String turnId,
    required bool webSearchRequested,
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
    required String? skill,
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
      // Do not wait for a model to guess a document tool call or repeat it.
      // Each binary block belongs to this user turn only.
      for (final block in userContent) {
        final document = block['_document'];
        if (document is! Map || document['scope'] is! String) continue;
        if (_apiService.cancelEpoch != pluginCancelEpoch) throw UserCancelledException();
        final excerpt = await ToolRegistry.documentExcerpt(document['scope'] as String);
        if (_apiService.cancelEpoch != pluginCancelEpoch ||
            (_isConversationActive(targetConvId) && _conversationProvider.wasResponseStopped)) {
          throw UserCancelledException();
        }
        if (excerpt == null || excerpt.trim().isEmpty) {
          throw ApiException(localizations.spaceUnavailable, code: 'ATTACHMENT_UNAVAILABLE');
        }
        final bounded = excerpt.length <= 50000 ? excerpt : excerpt.substring(0, 50000);
        block['text'] = PromptFirewall.guardUntrustedContent(
          LocalPiiRedactionFilter.redact(bounded), source: 'Document excerpt',
        );
      }
    }

    // Clean content blocks before sending to API (remove internal _document fields)
    final cleanedUserContent = Utils.cleanContentBlocks(userContent);

    if (cleanedUserContent.isNotEmpty) {
      contextMessages.add({"role": "user", "content": cleanedUserContent});
    }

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
      // Publish any queued text before taking a snapshot for a tool event.
      // Otherwise the event can temporarily replace a newer text prefix.
      if (_isConversationActive(targetConvId)) {
        _conversationProvider.flushStreamUpdates();
      }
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
      if (!journey.started && chunk.trim().isNotEmpty) journey.chunk();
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

    await _runToolLoop(
      turnId: turnId,
      pluginTurn: pluginTurn,
      pluginCancelEpoch: pluginCancelEpoch,
      modelId: modelId,
      localizations: localizations,
      aiMessageIndex: aiMessageIndex,
      langCode: langCode,
      targetConvId: targetConvId,
      generationTarget: generationTarget,
      onTitleReceived: onTitleReceived,
      activeMode: activeMode,
      skill: skill,
      flowMode: flowMode,
      flowParticipant: flowParticipant,
      memorySession: memorySession,
      modelData: modelData,
      isPremium: isPremium,
      isCharacterModel: isCharacterModel,
      enablefeatureReasoning: enablefeatureReasoning,
      webSearchRequested: webSearchRequested,
      contextMessages: contextMessages,
      ragActive: ragActive,
      setWebSearchActive: setWebSearchActive,
      setToolActivity: setToolActivity,
      nextStep: () {
        stepNumber++;
        stepOffset = null;
      },
      appendStreamChunk: appendStreamChunk,
    );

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
