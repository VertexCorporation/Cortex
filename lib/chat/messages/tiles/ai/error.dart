part of '../ai.dart';

class ChatFailureRow extends StatelessWidget {
  const ChatFailureRow({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final Message message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final ink = Theme.of(context).colorScheme.onSurface;
    final waiting = context.select<ConversationProvider, bool>(
      (conversation) =>
          conversation.isWaitingForResponse ||
          !identical(conversation.messages.lastOrNull, message),
    );
    final description = message.displayableText.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: VertexIcon(
            Icons.info_outline_rounded,
            size: 18,
            color: ink.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  description.isEmpty ? strings.requestFailed : description,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: ink.withValues(alpha: 0.78),
                  ),
                ),
              ),
              if (!waiting &&
                  onRetry != null &&
                  canRetryChatFailure(message.errorCode))
                TextButton.icon(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: ink,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  icon: const VertexIcon(Icons.refresh_rounded, size: 18),
                  label: Text(strings.retry),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
