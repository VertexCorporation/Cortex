part of '../conversation.dart';

extension _ConversationProviderSessions on ConversationProvider {
  Future<void> _sessionsStartNewConversationSession(
    String id,
    String title,
    String modelIdForStorage,
    Message userMessage, {
    String? modelTitleForStorage,
    String? modelImagePathForStorage,
  }) async {
    _conversationID = id;
    _conversationTitle = title;

    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
    );

    _responseBatch.discardText();
    _messages = [userMessage, thinkingMessage];
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    // Persist the new conversation structure — await sequentially so the
    // inbox stream never fires before the DB row actually exists.
    _publishChanges();
    await (() async {
      try {
        final persistedTitle = await ChatStorageService.saveConversation(
          id,
          title,
          [],
          modelId: modelIdForStorage,
          modelTitle: modelTitleForStorage,
          modelImagePath: modelImagePathForStorage,
        );
        if (persistedTitle != null && _conversationID == id) {
          _conversationTitle = persistedTitle;
          _publishChanges();
        }
        await ChatStorageService.upsertMessage(id, 0, userMessage);
      } catch (e) {
        debugPrint(
          '[ConversationProvider] Failed to persist new conversation: $e',
        );
      }
    })();
    CacheService.invalidateConversationCache();

    _publishChanges();
  }

  void _sessionsAppendMessageToConversation(Message userMessage) {
    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
      flowParticipant: userMessage.flowParticipant,
    );

    _responseBatch.publishText();
    _messages.add(userMessage);
    _messages.add(thinkingMessage);

    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        userMessage,
      );
    }

    _publishChanges();
  }

  int _sessionsAppendAssistantThinking({
    required String model,
    required String flowParticipant,
  }) {
    final message = Message(
      text: '',
      isUserMessage: false,
      isThinking: true,
      model: model,
      flowParticipant: flowParticipant,
    );
    _responseBatch.publishText();
    _messages.add(message);
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;
    _publishChanges();
    return _messages.length - 1;
  }

  void _sessionsStartEphemeralSession(
    String id,
    String modelIdForStorage,
    Message userMessage, {
    String? title,
  }) {
    _conversationID = id;
    _conversationTitle = title ?? "New Chat";
    _isEphemeral = true;

    final thinkingMessage = Message(
      text: "",
      isUserMessage: false,
      isThinking: true,
      model: userMessage.model,
    );

    _responseBatch.discardText();
    _messages = [userMessage, thinkingMessage];
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    _publishChanges();
  }

  Future<void> _sessionsPromoteToPersistentSession() async {
    if (!_isEphemeral || _conversationID == null || isFluxId(_conversationID)) return;

    final conversationId = _conversationID!;

    // We can use a generic title or generate one later.
    // For Flow Mode, we might have set a specific title in startEphemeralSession
    final title = _conversationTitle ?? "New Chat";

    final persistedTitle = await ChatStorageService.saveConversation(
      conversationId,
      title,
      [],
      modelId: _messages.first.model,
    );
    if (persistedTitle != null && _conversationID == conversationId) {
      _conversationTitle = persistedTitle;
      _publishChanges();
    }

    _responseBatch.publishText();
    final futures = <Future>[];
    for (int i = 0; i < _messages.length; i++) {
      futures.add(
        ChatStorageService.upsertMessage(conversationId, i, _messages[i]),
      );
    }
    await Future.wait(futures);

    _isEphemeral = false;
  }

  Future<void> _sessionsImportWidgetQaSession({
    required String id,
    required String prompt,
    required String answer,
    required String modelId,
    String? modelTitle,
    String? modelImagePath,
  }) async {
    _responseBatch.reset();

    final rawTitle = prompt.trim();
    final title = rawTitle.length > 36
        ? '${rawTitle.substring(0, 36)}…'
        : (rawTitle.isEmpty ? 'Cortex Widget' : rawTitle);
    final userMessage = Message(
      text: prompt,
      isUserMessage: true,
      model: modelId,
    );
    final assistantMessage = Message(
      text: answer,
      isUserMessage: false,
      isThinking: false,
      model: modelId,
    );

    _conversationID = id;
    _conversationTitle = title;
    _messages = [userMessage, assistantMessage];
    _isWaitingForResponse = false;
    _responseStopped = false;
    _isLoadingMessages = false;
    _justFinishedLoading = true;
    _isEphemeral = false;
    _publishChanges();

    try {
      final savedTitle = await ChatStorageService.saveConversation(
        id,
        title,
        const [],
        modelId: modelId,
        modelTitle: modelTitle,
        modelImagePath: modelImagePath,
      );
      if (savedTitle != null && _conversationID == id) {
        _conversationTitle = savedTitle;
      }
      await ChatStorageService.upsertMessage(id, 0, userMessage);
      await ChatStorageService.upsertMessage(id, 1, assistantMessage);
      CacheService.invalidateConversationCache();
      _publishChanges();
    } catch (error) {
      debugPrint('[ConversationProvider] Widget Q&A save failed: $error');
    }
  }
}
