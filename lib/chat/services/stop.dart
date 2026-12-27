// lib/chat/services/stop.dart

import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/api.dart';
import 'package:cortex/chat/services/offline.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:flutter/foundation.dart';
import '../../library/backend/data/service.dart';

/// Manages the logic for forcefully stopping a response generation from the AI.
class StopService {
  final ConversationProvider _conversationProvider;
  final ChatSessionProvider _sessionProvider;
  final ApiService _apiService;
  final OfflineService _offlineService;
  final ModelService _modelService;


  StopService({
    required this._conversationProvider,
    required this._sessionProvider,
    required this._apiService,
    required this._offlineService,
    required this._modelService,
  });

  /// Initiates the process to stop the AI's response generation.
  Future<void> stopResponse() async {
    if (!_conversationProvider.isWaitingForResponse) {
      debugPrint("[StopService] Not waiting for a response, nothing to stop.");
      return;
    }
    debugPrint("[StopService] Stop request initiated.");

    final langCode = _sessionProvider.getLocale().languageCode;
    final currentModelId = _sessionProvider.modelId;

    if (currentModelId != null &&
        Utils.isLocalModel(currentModelId,
            langCode: langCode, modelService: _modelService)) {
      _offlineService.stopGeneration();
      debugPrint("[StopService] Cancellation signal sent to OfflineService.");
    } else {
      _apiService.cancelRequests();
      debugPrint("[StopService] Cancellation signal sent to ApiService.");
    }

    _conversationProvider.flushStreamUpdates();
    final messages = _conversationProvider.messages;
    final int lastMessageIndex =
        messages.lastIndexWhere((m) => !m.isUserMessage && m.isThinking);

    if (lastMessageIndex == -1) {
      debugPrint(
          "[StopService] No 'thinking' AI message found. Finalizing state.");
      _conversationProvider.finishBotResponse(-1);
      return;
    }

    final aiMessage = messages[lastMessageIndex];

    // LOGIC UPDATE: Check hasAttachments instead of photoPath
    final bool wasJustThinking =
        aiMessage.text.trim().isEmpty && !aiMessage.hasAttachments;

    if (wasJustThinking) {
      debugPrint(
        "[StopService] Stopped in 'thinking' state with EMPTY content. "
        "Fading out AI bubble at index $lastMessageIndex, then removing.",
      );

      final conversationID = _conversationProvider.conversationID;
      _conversationProvider.fadeOutMessage(lastMessageIndex);
      final fading = _conversationProvider.messages[lastMessageIndex];
      // Offscreen tiles may never receive an animation callback.
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (_conversationProvider.conversationID != conversationID) return;
      final index = _conversationProvider.messages.indexWhere((m) => identical(m, fading));
      if (index >= 0) _conversationProvider.removeMessageAtIndex(index);
      if (conversationID != null && !_conversationProvider.isWaitingForResponse) {
        await ChatStorageService.saveCurrentMessages(
          conversationID, List.of(_conversationProvider.messages),
        );
      }
    } else {
      debugPrint(
        "[StopService] Stopped in 'writing' state. Finalizing message at index $lastMessageIndex.",
      );
      _conversationProvider.finishBotResponse(lastMessageIndex);
      final conversationID = _conversationProvider.conversationID;
      if (conversationID != null) {
        debugPrint("[StopService] Saving partially generated message to DB.");
        await ChatStorageService.saveCurrentMessages(
          conversationID,
          _conversationProvider.messages,
        );
      }
    }
    debugPrint("[StopService] Response stop process completed.");
  }
}
