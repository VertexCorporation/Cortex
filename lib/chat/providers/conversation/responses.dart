part of '../conversation.dart';

extension _ConversationProviderResponses on ConversationProvider {
  void _responsesPrepareForRegeneration(int aiMessageIndex, String newModelId) {
    if (aiMessageIndex < 0) {
      debugPrint(
        "[ConversationProvider] Invalid negative index for regeneration. Aborting.",
      );
      return;
    }

    // Atomically truncate the list. If the index is out of bounds (for appending),
    // it effectively takes the whole list.
    _responseBatch.publishText();
    if (aiMessageIndex <= _messages.length) {
      _messages = _messages.sublist(0, aiMessageIndex);
    } else {
      debugPrint(
        "[ConversationProvider] Invalid index $aiMessageIndex for list of length ${_messages.length}. Aborting regeneration prep.",
      );
      return;
    }

    // Create and add the new "thinking" placeholder.
    final thinkingPlaceholder = Message(
      text: "",
      isThinking: true,
      isUserMessage: false,
      isError: false,
      opacity: 1.0,
      // Ensure it's visible.
      model: newModelId,
    );
    _messages.add(thinkingPlaceholder);

    // Update the provider's state to reflect the new operation.
    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    _publishChanges();
    debugPrint(
      "[ConversationProvider] Atomically prepared for regeneration. List truncated to index $aiMessageIndex and 'thinking' bubble added.",
    );
  }

  void _responsesPrepareForContinuation(int aiMessageIndex) {
    if (aiMessageIndex < 0 || aiMessageIndex >= _messages.length) {
      debugPrint(
        "[ConversationProvider] Invalid index $aiMessageIndex for continuation. Aborting.",
      );
      return;
    }
    _responseBatch.publishText();
    final target = _messages[aiMessageIndex];
    if (target.isUserMessage) {
      debugPrint(
        "[ConversationProvider] Continuation target is a user message. Aborting.",
      );
      return;
    }

    _messages[aiMessageIndex] = target.copyWith(
      isThinking: true,
      isIncomplete: false,
      toolActivity: '',
    );

    _isWaitingForResponse = true;
    _responseStopped = false;
    _isLoadingMessages = false;

    _publishChanges();
    debugPrint(
      "[ConversationProvider] Prepared for continuation at index $aiMessageIndex (${target.text.length} chars kept).",
    );
  }

  void _responsesAppendToLastBotMessage(String chunk) => _responseBatch.append(chunk);

  void _responsesUpdateLastBotMessageSources(List<dynamic> sources) {
    if (_messages.isNotEmpty && !_messages.last.isUserMessage) {
      final lastMessage = _messages.last;

      // Merge with existing sources if they exist, or just use the new ones
      List<dynamic> updatedSources = [];
      if (lastMessage.webSearchSources != null) {
        // Fulcrum sends preview rows early and appends them again to each
        // provider list. Keep numbered references in provider order.
        final hasPreviews = sources.any((s) => s is Map && s['media'] is Map);
        updatedSources.addAll(lastMessage.webSearchSources!.where(
          (s) => !hasPreviews || s is! Map || s['media'] is! Map,
        ));
      }
      for (var source in sources) {
        // Prevent duplicates
        bool exists = updatedSources.any((existing) {
          if (existing is Map && source is Map) {
            final url = source['url'] ?? source['link'];
            return url != null && (existing['url'] ?? existing['link']) == url;
          }
          return existing == source;
        });
        if (!exists) {
          updatedSources.add(source);
        }
      }

      _messages[_messages.length - 1] = lastMessage.copyWith(
        webSearchSources: updatedSources.isNotEmpty ? updatedSources : null,
      );
      _responseBatch.schedule(); // Reuse throttle logic
    }
  }

  void _responsesFlushStreamUpdates() => _responseBatch.flush();

  void _responsesUpdateMessageAtIndex(int index, Message updatedMessage) {
    if (index >= 0 && index < _messages.length) {
      _messages[index] = updatedMessage;
      _publishChanges();
    }
  }

  void _responsesFadeOutMessage(int index) {
    if (index < 0 || index >= _messages.length) return;
    _messages[index] = _messages[index].copyWith(opacity: 0.0);
    _isWaitingForResponse = false;
    _publishChanges();
  }

  void _responsesRemoveMessageAtIndex(int index) {
    if (index >= 0 && index < _messages.length) {
      _messages.removeAt(index);
      _publishChanges();
    }
  }

  void _responsesFinishBotResponse(int index) {
    // Guard against race conditions (e.g. StopService vs SendService completion)
    if (!_isWaitingForResponse) return;
    _isWaitingForResponse = false;

    // Flush any pending stream updates before finalizing
    flushStreamUpdates();

    if (index >= 0 && index < _messages.length) {
      final msg = _messages[index];

      // COSMETIC: Strip trailing markdown horizontal rules (---) that some
      // models add at the end of their responses. Only strip standalone ---
      // on its own line (not inside code blocks or inline).
      String cleanedText = msg.text;
      cleanedText = cleanedText.replaceAll(RegExp(r'\n---\s*$'), '');
      cleanedText = cleanedText.trimRight();

      if (msg.isThinking) {
        _messages[index] = msg.copyWith(
          text: cleanedText,
          isThinking: false,
          includeInContext: true,
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      } else if (cleanedText != msg.text) {
        _messages[index] = msg.copyWith(
          text: cleanedText,
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      } else if (msg.pendingMediaType != MediaGenerationType.none) {
        _messages[index] = msg.copyWith(
          pendingMediaType: MediaGenerationType.none,
          toolActivity: '',
        );
      }
      if (_conversationID != null) {
        if (_isEphemeral) {
          promoteToPersistentSession().then((_) {
            ChatStorageService.upsertMessage(
              _conversationID!,
              index,
              _messages[index],
            );
          });
        } else {
          ChatStorageService.upsertMessage(
            _conversationID!,
            index,
            _messages[index],
          );
        }
      }
    }
    _publishChanges();
  }
}
