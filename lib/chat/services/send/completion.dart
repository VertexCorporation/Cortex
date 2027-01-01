part of '../send.dart';

extension _SendServiceCompletion on SendService {
  void _syncActiveMessageFromBackgroundBuffer(
    String convId,
    int aiMessageIndex,
    String modelId,
  ) {
    if (!_isConversationActive(convId)) return;

    _conversationProvider.flushStreamUpdates();
    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

    final currentMessage = messages[aiMessageIndex];
    if (currentMessage.isUserMessage) return;

    final bufferedText = _backgroundTaskService.peekBuffer(convId);
    final backgroundAttachments = _backgroundTaskService.getMediaAttachments(
      convId,
    );
    final mergedAttachments = List<String>.from(currentMessage.attachmentPaths);
    for (final path in backgroundAttachments) {
      if (!mergedAttachments.contains(path)) {
        mergedAttachments.add(path);
      }
    }

    var updatedMessage = currentMessage;
    if (bufferedText.isNotEmpty &&
        bufferedText != currentMessage.text &&
        bufferedText.length >= currentMessage.text.length) {
      updatedMessage = updatedMessage.copyWith(text: bufferedText);
    }
    if (mergedAttachments.length != currentMessage.attachmentPaths.length) {
      updatedMessage = updatedMessage.copyWith(
        attachmentPaths: mergedAttachments,
      );
    }
    final actual = _backgroundTaskService.responseModel(convId);
    if (actual != null || updatedMessage.model == null) {
      updatedMessage = updatedMessage.copyWith(model: actual ?? modelId);
    }

    if (updatedMessage != currentMessage) {
      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        updatedMessage,
      );
      _conversationProvider.flushStreamUpdates();
    }
  }

  /// Applies the server's explicit completion verdict (terminal `done` SSE
  /// event, `truncated: true`) to the in-memory AI message. Called right
  /// before `finishBotResponse` so the marker is part of the finalized
  /// message and gets persisted with it.
  void _applyStreamCompletionStatus(String convId, int aiMessageIndex) {
    if (!_backgroundTaskService.isTruncated(convId)) return;
    if (!_isConversationActive(convId)) return;
    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;
    final message = messages[aiMessageIndex];
    if (message.isUserMessage || message.isError || message.isIncomplete) {
      return;
    }
    _conversationProvider.updateMessageAtIndex(
      aiMessageIndex,
      message.copyWith(isIncomplete: true),
    );
  }

  Future<bool> _completionCheckGuestLimit(
    BuildContext context,
    AppLocalizations localizations,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final String today = DateTime.now().toIso8601String().substring(0, 10);

    final String lastDate = prefs.getString('guest_message_date') ?? '';
    int guestMessageCount = prefs.getInt('guest_message_count') ?? 0;

    if (lastDate != today) {
      guestMessageCount = 0;
      await prefs.setString('guest_message_date', today);
    }

    guestMessageCount++;
    await prefs.setInt('guest_message_count', guestMessageCount);

    // Guest limit check is now performed before this method is called.
    if ([5, 10, 25, 50, 100].contains(guestMessageCount)) {
      if (context.mounted) {
        showGuestLimitSheet(context, localizations);
      }
      return false; // Blocked this time
    }

    return true; // Allowed
  }

  void _recordSuccessfulTurn({
    required bool isServerSide,
    required List<String> currentAttachmentPaths,
    required bool offerReminder,
    required bool canPrompt,
    required VoidCallback onReminder,
    required VoidCallback onPrompt,
  }) {
    if (offerReminder) onReminder();
    AnalyticsService().logMessageSent(
      modelType: !isServerSide ? 'offline' : 'online',
      hasAttachments: currentAttachmentPaths.isNotEmpty,
    );
    if (canPrompt) onPrompt();
  }

  void _requestNotificationPermission(BuildContext context) {
    try {
      context
          .read<ExtrovertNotificationService>()
          .recordSentMessageAndMaybeRequestPermission()
          .ignore();
    } catch (e) {
      debugPrint(
        '[SendService] Notification permission prompt scheduling skipped',
      );
    }
  }
}
