part of '../ai.dart';

extension _AIMessageTileStateReveal on _AIMessageTileState {
  void _completeRegenerationExit() {
    if (!mounted || !_isRegenerating) return;

    final pendingText = _pendingRegenerationText;
    final pendingComplete = _pendingRegenerationComplete;
    _isRegenerating = false;
    _pendingRegenerationText = '';
    _pendingRegenerationComplete = false;
    // The exit transition is one-shot. Reset it before rebuilding the new
    // response so the next options row and header metadata are visible again.
    _regenerationExitCtl.value = 0;
    _regenerationMessage = null;
    _regenerationEmbeddedMedia = null;
    _parseCache.clear();
    _finishNotificationSent = false;

    // The network may have delivered the complete answer during the exit
    // animation. It still enters the same character reveal pipeline here.
    _headerEntryCtl.value = 0;
    _reveal.reset(pendingText, complete: pendingComplete);
    if (widget.message.isThinking && !widget.message.isError) {
      _thinkPulseCtl.repeat(reverse: true);
      _thinkRotateCtl.repeat();
    }
    if (widget.message.isThinking || pendingText.isNotEmpty || widget.embeddedMedia != null) {
      _headerEntryCtl.forward();
    }
    _startRevealClock();
    _updateView(() {});
  }

  void _beginRegenerationExit(
    Message oldMessage,
    Widget? oldEmbeddedMedia,
    Message newMessage,
  ) {
    if (_isRegenerating) return;

    _isRegenerating = true;
    _regenerationMessage = oldMessage;
    _regenerationEmbeddedMedia = oldEmbeddedMedia;
    _pendingRegenerationText = newMessage.displayableText;
    _pendingRegenerationComplete = !newMessage.isThinking;
    _revealTicker.stop();
    _finishNotificationSent = false;
    _completionScheduled = false;
    if (_thinkPulseCtl.isAnimating) _thinkPulseCtl.stop();
    if (_thinkRotateCtl.isAnimating) _thinkRotateCtl.stop();
    // Hold the Cortex mark at its resting scale during the outgoing controls
    // fade. Rotation/pulse resumes only when the new reveal is released.
    _thinkPulseCtl.value = 0;
    _regenerationExitCtl.forward(from: 0);
  }

  void _captureRegenerationUpdate() {
    _pendingRegenerationText = widget.message.displayableText;
    _pendingRegenerationComplete = !widget.message.isThinking;
  }

  bool _shouldShowFallbackNotice(BuildContext context, Message message) {
    if (!message.isServerFallback || !_isInitialLoad) {
      return false;
    }

    final conversation = context.read<ConversationProvider>();
    final messages = conversation.messages;
    final messageIndex = messages.indexOf(message);

    String? selectedModel;
    if (messageIndex >= 0) {
      for (var i = messageIndex - 1; i >= 0; i--) {
        final candidate = messages[i];
        if (candidate.isUserMessage) {
          selectedModel = candidate.model;
          break;
        }
      }
    }
    final normalized = (selectedModel ?? '').trim().toLowerCase();
    return normalized.isNotEmpty &&
        normalized != 'cortex/auto' &&
        normalized != 'dynamic';
  }

  void _onRevealChanged() {
    if (!mounted) return;
    const AiMessageRevealNotification().dispatch(context);
    if (!_visualComplete || _finishNotificationSent || _completionScheduled) {
      return;
    }
    _completionScheduled = true;
    final generation = _reveal.generation;
    // Dispatch after the frame containing the final fully opaque glyph.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _completionScheduled = false;
      if (!mounted ||
          _isRegenerating ||
          generation != _reveal.generation ||
          !_visualComplete ||
          _finishNotificationSent ||
          widget.message.isError) {
        return;
      }
      _finishNotificationSent = true;
      _updateView(() {});
      const AiStreamFinishedNotification().dispatch(context);
      if (widget.message.hasAttachments) {
        Provider.of<ArtsProvider>(context, listen: false).loadMedia();
      }
    });
  }

  void _acceptStreamText() {
    _reveal.accept(
      widget.message.displayableText,
      complete: !widget.message.isThinking,
    );
    _startRevealClock();
  }

  void _onStreamToken() {
    if (!mounted || widget.message.isError || _isRegenerating) return;
    // copyWithText publishes before the provider replaces its Message snapshot.
    // Read the notifier's value, not the old immutable widget.message.text.
    final text = widget.message
        .copyWith(text: widget.message.notifier.value)
        .displayableText;
    _reveal.accept(text, complete: false);
    if (text.isNotEmpty) {
      if (!_headerEntryCtl.isAnimating && !_headerEntryCtl.isCompleted) {
        _headerEntryCtl.forward();
      }
      _startRevealClock();
    }
  }
}
