part of '../ai.dart';

class _AiBodyContent extends StatelessWidget {
  static final _leadingColons = RegExp(r'^[\s:]+');
  static final _thinkStart = RegExp(r'<think\b[^>]*>', caseSensitive: false);
  static final _thinkEnd = RegExp(r'</think\s*>', caseSensitive: false);

  final bool dynamicHeader;
  final Message message;
  final Widget? embeddedMedia;
  final bool mediaAboveText;
  final RevealTimeline reveal;
  final double scale;
  final Map<String, List<InlineSpan>> parseCache;
  final VoidCallback? onContinue;

  const _AiBodyContent({
    required this.dynamicHeader,
    required this.message,
    this.embeddedMedia,
    required this.mediaAboveText,
    required this.reveal,
    required this.scale,
    required this.parseCache,
    this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final text = reveal.displayText;
    final searching = message.isWebSearchActive && message.isThinking;
    final hasSearch =
        searching || (message.webSearchSources?.isNotEmpty ?? false);
    final hasMedia = embeddedMedia != null;
    final hasIncompleteNotice =
        message.isIncomplete && !message.isThinking && !message.isError;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final blocks = <Widget>[];
    final events = [
      for (final raw in message.toolSteps) ChatActivity.decode(raw),
      if (message.toolActivity.isNotEmpty)
        ChatActivity.decode(message.toolActivity, active: true),
    ];
    bool eventsAtBoundary(int end) => events.any((e) => e.offset == end);
    var cursor = 0;

    void paragraph(int end) {
      if (end <= cursor) return;
      var value = text.substring(cursor, end);
      if (cursor > 0 && text[cursor - 1] == '>') {
        value = value.replaceFirst(_leadingColons, '');
      } else if (cursor > 0) {
        value = value.trimLeft();
      }
      if (value.trim().isNotEmpty) {
        final liveTail = end == text.length && !eventsAtBoundary(end);
        final content = _buildContent(context, scale, liveTail ? value : value.trimRight(), liveTail);
        blocks.add(
          SizedBox(
            key: ValueKey('text-$cursor'),
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.only(top: 3 * scale, left: 2 * scale),
              child: reduced || !liveTail
                  ? content
                  : AnimatedSize(
                      alignment: AlignmentDirectional.topStart,
                      duration: const Duration(milliseconds: 155),
                      curve: Curves.easeOutCubic,
                      child: content,
                    ),
            ),
          ),
        );
      }
      cursor = end;
    }

    // Use display-text offsets, never inject control markers into markdown.
    // Consume a reasoning block as a unit, even for stale saved offsets.
    void through(int end) {
      while (cursor < end) {
        final start = _thinkStart.allMatches(text, cursor).firstOrNull;
        if (start == null || start.start >= end) {
          paragraph(end);
          return;
        }
        paragraph(start.start);
        final close = _thinkEnd.allMatches(text, start.end).firstOrNull;
        final detail = text
            .substring(start.end, close?.start ?? text.length)
            .trim();
        if (detail.isNotEmpty) {
          blocks.add(
            ActivityFade(
              key: ValueKey('thought-${start.start}'),
              child: ThinkingWidget(
                content: detail,
                isFinished: close != null || !message.isThinking,
                scale: scale,
                reveal: reveal,
              ),
            ),
          );
        }
        cursor = close?.end ?? text.length;
      }
    }

    for (final (index, event) in events.indexed) {
      final offset = event.offset.clamp(0, text.length);
      // A partial reveal can still be catching up to the tool boundary.
      if (event.offset > text.length && !reveal.visualComplete) break;
      through(offset);
      blocks.add(
        ToolActivityWidget(
          key: ValueKey('tool-$index-${event.id}'),
          activity: event,
          scale: scale,
        ),
      );
    }
    through(text.length);
    if (!dynamicHeader && blocks.isEmpty &&
        !hasSearch &&
        !hasMedia &&
        message.isThinking &&
        !message.isError) {
      blocks.add(
        ActivityFade(
          child: ThinkingWidget(content: '', scale: scale),
        ),
      );
    }

    final mediaBlock = Padding(
      padding: EdgeInsets.only(
        top: 8 * scale,
        left: 2 * scale,
        right: 2 * scale,
      ),
      child: reduced
          ? embeddedMedia
          : AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.centerLeft,
              child: embeddedMedia,
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
          alignment: Alignment.topLeft,
          child: AnimatedSwitcher(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 185),
            layoutBuilder: (child, previous) => Stack(
              alignment: AlignmentDirectional.topStart,
              children: [...previous, ?child],
            ),
            child: hasSearch && (searching || !reveal.visualComplete)
                ? WebActivityWidget(
                    active: searching,
                    sources: message.webSearchSources ?? const [],
                    scale: scale,
                  )
                : const SizedBox.shrink(),
          ),
        ),
        if (hasMedia && mediaAboveText) mediaBlock,
        ...blocks,
        if (hasSearch && !message.isError)
          SearchMedia(sources: message.webSearchSources),
        if (hasMedia && !mediaAboveText) mediaBlock,
        if (hasIncompleteNotice)
          Padding(
            padding: EdgeInsets.only(top: 6 * scale, left: 2.0 * scale),
            child: _TruncationNotice(scale: scale, onContinue: onContinue),
          ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, double s, String text, bool liveTail) {
    PreferenceScope.watch(context);
    s *= Preferences.instance.font;
    final baseStyle = TextStyle(
      // Use a single paragraph style throughout the entire reveal.
      fontFamily: DefaultTextStyle.of(context).style.fontFamily,
      fontSize: 17 * s,
      height: Preferences.instance.leading,
      color: AppColors.primaryColor.inverted,
    );
    // Parsing runs only when the visible source changes. Fade-only ticks are
    // handled by the paragraph opacity mask without rebuilding Markdown.
    final spans = _getParsedSpans(context, text, s);
    return RepaintBoundary(
      child: SelectionArea(
        child: RevealText(
          timeline: reveal,
          anticipateWrap: liveTail,
          text: TextSpan(style: baseStyle, children: spans),
        ),
      ),
    );
  }

  List<InlineSpan> _getParsedSpans(
    BuildContext context,
    String text,
    double s,
  ) {
    if (text.isEmpty) return [];
    final colorKey = AppColors.primaryColor.inverted.toARGB32();
    final citationKey = message.webSearchSources.toString();
    final cacheKey =
        '$text:${reveal.visualComplete}:$citationKey:$s:$colorKey:${Pref.leading.value}:${Pref.wrap.value}';
    if (parseCache.containsKey(cacheKey)) return parseCache[cacheKey]!;

    final spans = parseText(
      context,
      text,
      fontSize: 17 * s,
      isFinished: reveal.visualComplete,
      citations: message.webSearchSources,
    );

    parseCache[cacheKey] = spans;
    if (parseCache.length > 8) {
      final key = parseCache.keys.first;
      parseCache.remove(key);
    }
    return spans;
  }
}

/// Compact inline notice shown when the server explicitly reported that the
/// response was cut short (`finish_reason: "length"` / `"content_filter"` or
/// a stream that ended without a finish chunk). Rendered from the persisted
/// `isIncomplete` marker, so the truncation stays visible after the chat is
/// reopened instead of a partial answer masquerading as a complete one.
/// When [onContinue] is provided, the notice carries a "Continue generating"
/// action that resumes the response exactly where the model stopped.
class _TruncationNotice extends StatelessWidget {
  final double scale;
  final VoidCallback? onContinue;

  const _TruncationNotice({required this.scale, this.onContinue});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            VertexIcon(
              Icons.content_cut,
              size: 13 * scale,
              color: AppColors.tertiaryColor,
            ),
            SizedBox(width: 5 * scale),
            Flexible(
              child: Text(
                localizations.responseTruncatedNotice,
                style: TextStyle(
                  color: AppColors.tertiaryColor,
                  fontSize: 13 * scale,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
        if (onContinue != null)
          Padding(
            padding: EdgeInsets.only(top: 2 * scale, left: 2.0 * scale),
            child: SizedBox(
              height: 26 * scale,
              child: TextButton.icon(
                onPressed: onContinue,
                icon: VertexIcon(
                  Icons.play_arrow,
                  size: 14 * scale,
                  color: AppColors.tertiaryColor,
                ),
                label: Text(
                  localizations.continueGenerating,
                  style: TextStyle(
                    color: AppColors.tertiaryColor,
                    fontSize: 13 * scale,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.symmetric(
                    horizontal: 6 * scale,
                    vertical: 0,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
