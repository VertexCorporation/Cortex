import 'dart:async';

import 'package:flutter/foundation.dart';

import '../messages/messages.dart';

/// Batches unpublished text and source updates for the active response.
/// Always read the current list as the provider can replace it between frames.
class ResponseBatch {
  ResponseBatch(this._messages, this._notify);

  final List<Message> Function() _messages;
  final VoidCallback _notify;
  static const _interval = Duration(milliseconds: 16);
  Timer? _timer;
  bool _dirty = false;
  // Only unpublished deltas. Metadata-only copies retain their notifier,
  // while a replacement response gets an independent stream identity.
  final _pendingText = StringBuffer();
  ValueNotifier<String>? _pendingOwner;

  void discardText() {
    _pendingText.clear();
    _pendingOwner = null;
  }

  /// Commit text without forcing an extra provider notification.
  void publishText() {
    if (_pendingText.isEmpty) return;
    final messages = _messages();
    final message = messages.lastOrNull;
    if (message == null || !identical(message.notifier, _pendingOwner)) {
      discardText();
      return;
    }
    final text = message.text + _pendingText.toString();
    discardText();
    messages[messages.length - 1] = message.copyWithText(text);
  }

  void append(String chunk) {
    if (chunk.isEmpty) return;
    final messages = _messages();
    final last = messages.lastOrNull;
    if (last == null || last.isUserMessage) {
      discardText();
      final initial = chunk.startsWith('\n') ? chunk.trimLeft() : chunk;
      messages.add(
        Message(text: initial, isUserMessage: false, isThinking: true),
      );
    } else {
      if (!identical(_pendingOwner, last.notifier)) discardText();
      final first = last.text.isEmpty && _pendingText.isEmpty;
      if (first && chunk.trimLeft().isEmpty) return;
      _pendingOwner = last.notifier;
      _pendingText.write(first && chunk.startsWith('\n') ? chunk.trimLeft() : chunk);
      if (!first) {
        schedule();
        return;
      }
    }
    // First token bypasses throttling. Subsequent chunks share the UI timer.
    _dirty = true;
    flush();
  }

  void schedule() {
    _dirty = true;
    if (_timer?.isActive != true) {
      _timer = Timer(_interval, flush);
    }
  }

  void flush() {
    _timer?.cancel();
    _timer = null;
    if (!_dirty) return;
    _dirty = false;
    publishText();
    _notify();
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _dirty = false;
    discardText();
  }
}
