// lib/sync/open_conversation.dart
//
// Which conversation is currently on screen. Remote changes for that chat are
// parked in `sync_inbox` and applied when it closes, so a sync never rewrites
// a chat the user (or a streaming response) is actively writing to.

import 'package:flutter/foundation.dart';

class OpenConversationTracker {
  OpenConversationTracker._();

  static final ValueNotifier<String?> current = ValueNotifier<String?>(null);

  static void set(String? conversationId) {
    if (current.value != conversationId) current.value = conversationId;
  }

  static bool isOpen(String? conversationId) =>
      conversationId != null && current.value == conversationId;
}
