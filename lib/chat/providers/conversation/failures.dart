part of '../conversation.dart';

extension _ConversationProviderFailures on ConversationProvider {
  void _failuresSetErrorMessage(
    int index,
    String errorMessage,
    bool isContentFlagError, {
    String? errorCode,
  }) {
    if (index < 0 || index >= _messages.length) return;

    _responseBatch.publishText();
    final aiMessage = _messages[index];

    // REFACTORED: We want to show the error message to the user (e.g. "Check your internet")
    // instead of silently removing the bubble, which makes it look like the app is ignoring them.

    // Only fade out if there is NO error message (which shouldn't happen usually)
    if (aiMessage.isThinking &&
        aiMessage.text.isEmpty &&
        errorMessage.isEmpty) {
      debugPrint(
        "[ConversationProvider] Error/Stop occurred with empty message. Fading out.",
      );
      _messages[index] = aiMessage.copyWith(opacity: 0.0);
      _isWaitingForResponse = false;
      _publishChanges();

      final cleanupToken = ++_lastCleanupToken;
      Future.delayed(const Duration(milliseconds: 250), () {
        if (cleanupToken != _lastCleanupToken) return;
        if (index < _messages.length && _messages[index].opacity == 0.0) {
          _messages.removeAt(index);
          _publishChanges();
        }
      });
      return;
    }

    _messages[index] = aiMessage.copyWith(
      text: errorMessage,
      isThinking: false,
      isError: true,
      errorCode: errorCode,
      pendingMediaType: MediaGenerationType.none,
      includeInContext: false,
      toolActivity: '',
    );

    if (_conversationID != null && !_isEphemeral) {
      ChatStorageService.upsertMessage(_conversationID!, index, _messages[index]);
    }

    if (isContentFlagError && index > 0) {
      final userMessageIndex = index - 1;
      final userMessage = _messages[userMessageIndex];
      if (userMessage.isUserMessage) {
        _messages[userMessageIndex] = userMessage.copyWith(
          includeInContext: false,
        );
        if (_conversationID != null) {
          ChatStorageService.updateStoredMessage(
            _conversationID!,
            _messages[userMessageIndex],
            userMessageIndex,
          );
        }
      }
    }

    _isWaitingForResponse = false;
    _publishChanges();
  }

  void _failuresShowSendError(
    Message userMessage,
    String errorMessage,
    bool isContentFlagError, {
    String? errorCode,
  }) {
    if (_messages.isNotEmpty && _messages.last.isThinking) {
      setErrorMessage(_messages.length - 1, errorMessage, isContentFlagError,
          errorCode: errorCode);
      return;
    }

    final finalUserMessage = userMessage.copyWith(
      includeInContext: !isContentFlagError,
    );
    final errorAIMessage = Message(
      text: errorMessage,
      isUserMessage: false,
      isError: true,
      errorCode: errorCode,
      pendingMediaType: MediaGenerationType.none,
      includeInContext: false,
    );

    _messages.add(finalUserMessage);
    _messages.add(errorAIMessage);

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        finalUserMessage,
      );
      ChatStorageService.upsertMessage(
        _conversationID!, _messages.length - 1, errorAIMessage,
      );
    }

    _isWaitingForResponse = false;
    _publishChanges();
  }

  int? _failuresShowCreditRecovery(Message userMessage, String recoveryText) {
    // Mid-send failures leave the "thinking" bubble in place — convert it
    // into the recovery reply instead of appending a duplicate pair.
    if (_messages.isNotEmpty && _messages.last.isThinking) {
      final index = _messages.length - 1;
      _messages[index] = _messages.last.copyWith(
        text: recoveryText,
        isThinking: false,
        isError: false,
      );
      if (_conversationID != null) {
        ChatStorageService.updateStoredMessage(
          _conversationID!,
          _messages[index],
          index,
        );
      }
      _isWaitingForResponse = false;
      _publishChanges();
      return index;
    }

    final recoveryAiMessage = Message(text: recoveryText, isUserMessage: false);

    _responseBatch.publishText();
    _messages.add(userMessage);
    _messages.add(recoveryAiMessage);

    if (_conversationID != null) {
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 2,
        userMessage,
      );
      ChatStorageService.upsertMessage(
        _conversationID!,
        _messages.length - 1,
        recoveryAiMessage,
      );
    }

    _isWaitingForResponse = false;
    _publishChanges();
    return _messages.length - 1;
  }

  void _failuresUpdateCreditRecoveryText(
    int index,
    String text, {
    String? expectedConversationId,
  }) {
    if (expectedConversationId != null &&
        _conversationID != expectedConversationId) {
      return;
    }
    if (index < 0 || index >= _messages.length) return;
    final message = _messages[index];
    if (message.isUserMessage || message.isError || message.isThinking) return;
    if (message.text == text) return;

    _messages[index] = message.copyWith(text: text);
    if (_conversationID != null) {
      ChatStorageService.updateStoredMessage(
        _conversationID!,
        _messages[index],
        index,
      );
    }
    _publishChanges();
  }
}
