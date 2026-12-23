import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// External input can only open the composer. Only verified notifications
/// can create a reply with a destination and permission to send.
sealed class ChatAction {
  const ChatAction(this.text);
  final String text;
}

final class ComposeAction extends ChatAction {
  const ComposeAction(super.text, {this.image, this.importFailed = false});
  final bool importFailed;
  final String? image;

  static ComposeAction? fromPlatform(Object? value) {
    if (value is! Map || value['text'] is! String) return null;
    final path = value['image'];
    if (path != null && (path is! String || path.isEmpty)) return null;
    return ComposeAction(value['text'] as String, image: path as String?,
        importFailed: value['error'] == 'import');
  }
}

final class ReplyAction extends ChatAction {
  const ReplyAction(super.text, this.conversationId, this.owner);
  final String conversationId;
  final String owner;
}

/// Retain replies while the app bootstraps. Native imports are pulled after
/// the first chat session has initialized and on return from a share sheet.
class ChatActions {
  static final instance = ChatActions();
  static const _channel = MethodChannel('com.vertex.cortex/actions');
  final _pending = Queue<ChatAction>();
  Future<void> Function(ChatAction)? _handler;
  AppLifecycleListener? _listener;
  bool _draining = false;
  bool _requested = false;

  void attach(Future<void> Function(ChatAction) handler) {
    _handler = handler;
    _listener?.dispose();
    _listener = AppLifecycleListener(onResume: _schedule);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'available') _schedule();
    });
    _schedule();
  }

  void detach(Future<void> Function(ChatAction) handler) {
    if (_handler != handler) return;
    _listener?.dispose();
    _listener = null;
    _handler = null;
    _channel.setMethodCallHandler(null);
  }

  void enqueue(ReplyAction action) {
    _pending.add(action);
    _schedule();
  }

  void _schedule() {
    _requested = true;
    if (_handler != null && !_draining) unawaited(_drain());
  }

  Future<void> _drain() async {
    _draining = true;
    try {
      while (_handler != null &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _requested = false;
        if (_pending.isEmpty) {
          try {
            final item = ComposeAction.fromPlatform(
              await _channel.invokeMethod<Object?>('take'),
            );
            if (item != null) _pending.add(item);
          } on MissingPluginException {
            // Widget tests and platforms without a native inbox.
          } on PlatformException {
            debugPrint('Could not read a system draft.');
          }
        }
        if (_pending.isEmpty) {
          if (_requested) continue;
          break;
        }
        final handle = _handler;
        if (handle == null ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          break;
        }
        try {
          await handle(_pending.removeFirst());
        } catch (error) {
          debugPrint('System action failed: ${error.runtimeType}');
        }
      }
    } finally {
      _draining = false;
    }
  }
}
