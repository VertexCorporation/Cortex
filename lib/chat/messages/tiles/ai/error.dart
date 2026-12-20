part of '../ai.dart';

class ChatFailureRow extends StatelessWidget {
  const ChatFailureRow({required this.message, required this.onRetry});

  final Message message;
  final VoidCallback? onRetry;

  bool _canRetry(ConversationProvider chat) {
    final items = chat.messages;
    // Regeneration truncates history. Never expose it on an older failure.
    return !chat.isWaitingForResponse &&
        items.length >= 2 &&
        identical(items.last, message) &&
        items[items.length - 2].isUserMessage &&
        items[items.length - 2].includeInContext;
  }

  @override
  Widget build(BuildContext context) {
    if (!message.isError) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final detail = message.displayableText.trim();
    final ink = AppColors.primaryColor.inverted;
    final retry = onRetry != null &&
        detail != l.errorPromptFlagged &&
        detail != l.errorReachedLimit &&
        context.select<ConversationProvider, bool>(_canRetry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, size: 18, color: ink),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  detail.isEmpty ? l.requestFailed : detail,
                  style: TextStyle(color: ink.withValues(alpha: .78), height: 1.4),
                ),
              ),
            ),
          ],
        ),
        if (retry)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: ink),
            onPressed: () {
              if (_canRetry(context.read<ConversationProvider>())) onRetry!();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l.retry),
          ),
      ],
    );
  }
}
