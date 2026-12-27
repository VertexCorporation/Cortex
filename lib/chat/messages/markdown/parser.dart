import 'package:cortex/chat/screen/widgets/sources.dart';
import 'package:cortex/app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cortex/theme.dart';
import 'patterns.dart';
import 'streaming.dart';
import 'utils.dart';
import 'inline.dart';
import 'blocks.dart';

final _checkEmoji = RegExp(r'(?<=\n|^)\s*[✅❌✓✗]\s*(?=\n|$)');
final _newlineGtNewline = RegExp(r'\n>\s*\n');
final _brTag = RegExp(r'<\s*br\s*/?\s*>|<\s*/\s*br\s*>', caseSensitive: false);
final _memoryOpen = RegExp(r'\s*<memory[)>]?[\s\S]*?(?:</memory[)>]?|$)\s*',
    caseSensitive: false);
final _sourceHeader = RegExp(
    r'(?:\n|^)#{1,6}[ \t]*(?:Sources|References|Citations|Kaynaklar|Referanslar):?[ \t]*$',
    caseSensitive: false,
    multiLine: true);
final _closedThink =
    RegExp(r'<think\b[^>]*>([\s\S]*?)</think\s*>', caseSensitive: false);
final _unclosedThink =
    RegExp(r'<think\b[^>]*>([\s\S]*)$', caseSensitive: false);
final _cleanThinkTags = RegExp(r'</?think>', caseSensitive: false);
final _leadingColon = RegExp(r'^[\s:]+');
final _trailingNewlines = RegExp(r'^\n+|\n+$');
final _tableSeparator =
    RegExp(r'^\s*\|(?:\s*:?-+:?\s*\|)+\s*$', multiLine: true);
final _headingPrefix = RegExp(r'^#+\s*');
final _horizontalRule = RegExp(r'^---$', multiLine: true);
final _horizontalRuleAny = RegExp(r'^\s*([*\-_]){3,}\s*$', multiLine: true);
final _markdownItalic = RegExp(r'[*_](.+?)[*_]', dotAll: true);
final _emojiChars = RegExp(r'[✅❌✓✗]');
final _multiSpaces = RegExp(r'[ \t]{2,}', multiLine: true);
final _multiNewlines = RegExp(r'(\s*\n\s*){2,}');
final _blockquotePrefix = RegExp(r'^\s*>\s?');

final _functionTag = RegExp(
    r'\s*<function(?:-call)?[)>]?[\s\S]*?(?:</function(?:-call)?[)>]?|$)\s*',
    caseSensitive: false);

final _widgetBlock = RegExp(r'<<<WIDGET:([A-Za-z0-9_-]+)>>>[\s\S]*?<<<END>>>',
    caseSensitive: false);

final _usingToolLine = RegExp(r'\n?\*Using [^*]+\.\.\.[^*]*\*\s*[✅❌✓✗]?\s*\n?');

// Collect once for the whole completed answer, even if tool events split
// the rendered Markdown into several independent paragraphs.
List<Source> messageSources(String text, List<dynamic>? citations) {
  final byUrl = <String, Source>{};
  void add(Object? raw, [Object? label]) {
    if (raw is! String) return;
    final url = raw.trim();
    final uri = webDestination(url);
    if (uri == null || isGeneratedFileLink(url)) return;
    final key = uri.toString();
    final previous = byUrl[key];
    final title = label is String ? label.trim() : '';
    if (previous != null && (previous.title.isNotEmpty || title.isEmpty)) return;
    byUrl[key] = Source(index: previous?.index ?? byUrl.length + 1, url: url, title: title);
  }

  for (final item in citations ?? const []) {
    if (item is Map) {
      add(item['url'] ?? item['link'], item['title'] ?? item['name']);
    } else if (item is Source) {
      add(item.url, item.title);
    } else {
      add(item);
    }
  }
  if (text.contains('://')) {
    final prose = text
        .replaceAll(RegexPatterns.codeBlock, ' ')
        .replaceAll(RegexPatterns.inlineCode, ' ')
        .replaceAll(RegexPatterns.thinking, ' ')
        .replaceAll(_widgetBlock, ' ')
        .replaceAll(_memoryOpen, ' ')
        .replaceAll(_functionTag, ' ');
    for (final match in _webLinks.allMatches(prose)) {
      add(match.group(2) ?? match.group(3), match.group(1));
    }
  }
  return byUrl.values.toList(growable: false);
}

final _webLinks = RegExp('${RegexPatterns.link.pattern}|${RegexPatterns.bareUrl.pattern}');

List<InlineSpan> parseText(BuildContext context, String text,
    {double? fontSize, bool isFinished = false, List<dynamic>? citations}) {
  try {
    // A widget marker is appended atomically, but the character reveal can
    // briefly expose its prefix. Hide an unfinished marker so the protocol
    // text never flashes in the chat bubble.
    final lastWidgetStart = text.lastIndexOf('<<<WIDGET:');
    if (lastWidgetStart >= 0 &&
        !_widgetBlock.hasMatch(text.substring(lastWidgetStart))) {
      text = text.substring(0, lastWidgetStart);
    }
    text = text.replaceAll(_usingToolLine, '');
    text = text.replaceAll(_checkEmoji, '');
    text = text.replaceAll(_newlineGtNewline, '\n');
    text = text.replaceAllMapped(_brTag, (_) => '\n');
    text = text.replaceAll(_memoryOpen, '');

    text = mergeFragmentedThinkingBlocks(text);
    text = text.replaceAllMapped(_functionTag, (_) => '');
    text = _stripTrailingHorizontalRule(text);

    List<Source> sources = [];
    final match = _sourceHeader.firstMatch(text);

    if (match != null) {
      int headerStart = match.start;
      String potentialSourceText = text.substring(match.end).trim();

      final sourceLines = potentialSourceText.split('\n');
      bool validSourcesFound = false;
      int indexCounter = 1;

      for (var line in sourceLines) {
        line = line.trim();
        if (line.isEmpty) continue;

        final linkMatch = RegExp(
                r'(?:^\d+\.?\s*|^-\s*)?\[([^\]\r\n]+)\]\(((?:\\.|[^()\r\n]|\([^()\r\n]*\))*)\)')
            .firstMatch(line);
        if (linkMatch != null) {
          sources.add(Source(
              index: indexCounter++,
              title: linkMatch.group(1)!,
              url: linkMatch.group(2)!));
          validSourcesFound = true;
          continue;
        }

        final bareUrlMatch =
            RegExp(r'\[(\d+)\]\s*(https?://\S+)').firstMatch(line);
        if (bareUrlMatch != null) {
          sources.add(Source(
              index: int.tryParse(bareUrlMatch.group(1)!) ?? indexCounter++,
              title: "Source ${bareUrlMatch.group(1)}",
              url: bareUrlMatch.group(2)!));
          validSourcesFound = true;
          continue;
        }
      }

      if (validSourcesFound && sources.isNotEmpty) {
        text = text.substring(0, headerStart).trim();
      }
    }

    text = text.trim();

    // Streaming provisional layer: while tokens are still arriving
    // (isFinished == false) a dangling paired delimiter would otherwise
    // show as raw syntax (`**bold`, `\(...`, `\[…`, an open ``` fence)
    // until its closer arrives. closeStreamingDelimiters only ever appends
    // the missing closer — bounded per construct, masked against code, and
    // validated against the finalized patterns — so the finalized rules
    // themselves are untouched and a closed message parses byte-identically
    // to before this layer existed.
    if (!isFinished) {
      try {
        text = closeStreamingDelimiters(text);
      } catch (_) {
        // Best effort only: on any unexpected failure the raw text renders
        // exactly as it did before this layer existed.
      }
    }

    List<dynamic>? activeCitations = citations;
    if ((activeCitations == null || activeCitations.isEmpty) &&
        sources.isNotEmpty) {
      activeCitations = sources.map((s) => s.url).toList();
    }

    final fs = fontSize ?? baseFs(context);
    final patterns = RegexPatterns.blockPatterns;

    final blockMatches = <MatchRange>[];

    for (final entry in patterns.entries) {
      for (final match in entry.value.allMatches(text)) {
        blockMatches.add(MatchRange(
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            type: entry.key));
      }
    }

    // Tool results are inserted as atomic markers by SendService. Treat them
    // as block spans so weather, chart and code widgets survive markdown
    // parsing instead of being silently stripped from the response.
    for (final match in _widgetBlock.allMatches(text)) {
      blockMatches.add(MatchRange(
        start: match.start,
        end: match.end,
        text: match.group(0)!,
        type: 'toolWidget',
      ));
    }

    blockMatches.sort((a, b) => a.start - b.start);

    final finalBlockMatches = <MatchRange>[];
    if (blockMatches.isNotEmpty) {
      finalBlockMatches.add(blockMatches.first);
      for (int i = 1; i < blockMatches.length; i++) {
        if (blockMatches[i].start >= finalBlockMatches.last.end) {
          finalBlockMatches.add(blockMatches[i]);
        }
      }
    }

    final inlinePatterns = RegexPatterns.inlinePatterns;

    final spans = <InlineSpan>[];
    int currentIndex = 0;

    for (final blockMatch in finalBlockMatches) {
      if (blockMatch.start > currentIndex) {
        var betweenText = text.substring(currentIndex, blockMatch.start);
        if (blockMatch.type == 'horizontalRule') betweenText = betweenText.trimRight();
        spans.addAll(processInlineElements(
            context, betweenText, inlinePatterns, fs,
            citations: activeCitations));
      }

      if (blockMatch.type == 'bulletList') {
        final content =
            RegexPatterns.bulletList.firstMatch(blockMatch.text)?.group(1) ??
                '';
        final inlineSpans = processInlineElements(
            context, content, inlinePatterns, fs,
            citations: activeCitations);

        spans.add(TextSpan(
          text: '•  ',
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: fs,
            height: 1.5,
          ),
        ));
        spans.addAll(inlineSpans);
      } else {
        spans.add(processBlockMatch(context, blockMatch, inlinePatterns, fs,
            isFinished: isFinished,
            citations: activeCitations));
      }

      currentIndex = blockMatch.end;
      if (blockMatch.type == 'horizontalRule') {
        while (currentIndex < text.length && (text[currentIndex] == '\n' || text[currentIndex] == '\r')) {
          currentIndex++;
        }
      }
    }

    if (currentIndex < text.length) {
      final remainingText = text.substring(currentIndex);
      spans.addAll(processInlineElements(
          context, remainingText, inlinePatterns, fs,
          citations: activeCitations));
    }

    return spans;
  } catch (_) {
    if (kDebugMode) {
      debugPrint('[Markdown] parser fallback');
    }
    return [
      TextSpan(
          text: text,
          style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: baseFs(context)))
    ];
  }
}

String mergeFragmentedThinkingBlocks(String text) {
  final closedMatches = _closedThink.allMatches(text).toList();
  if (closedMatches.isEmpty) {
    final unclosedMatch = _unclosedThink.firstMatch(text);
    if (unclosedMatch == null) return text;
    final content = unclosedMatch.group(1)?.trim() ?? '';
    if (content.isEmpty) return text;
    final cleaned = content.replaceAll(_cleanThinkTags, '');
    final cleanedText = text.replaceFirst(_unclosedThink, '');
    return '<think>$cleaned\n$cleanedText';
  }

  final buf = StringBuffer();
  bool hasUnclosed = false;
  int lastEnd = 0;

  for (final match in closedMatches) {
    final content = match.group(1)?.trim() ?? '';
    final cleaned = content.replaceAll(_cleanThinkTags, '');
    if (cleaned.isNotEmpty) {
      buf.write(cleaned);
      buf.write('\n\n');
    }
    lastEnd = match.end;
  }

  String remaining = text.substring(lastEnd);
  final unclosedMatch = _unclosedThink.firstMatch(remaining);
  if (unclosedMatch != null) {
    final content = unclosedMatch.group(1)?.trim() ?? '';
    if (content.isNotEmpty) {
      final cleaned = content.replaceAll(_cleanThinkTags, '');
      buf.write(cleaned);
      hasUnclosed = true;
    }
    remaining = remaining.replaceFirst(_unclosedThink, '');
  }

  final merged = buf.toString().trim();
  if (merged.isEmpty) return text;

  remaining = remaining.replaceFirst(_leadingColon, '');
  remaining = remaining.trim();
  remaining = remaining.replaceFirst(_trailingNewlines, '');

  final tag = hasUnclosed ? '<think>$merged' : '<think>$merged</think>';
  final sep = remaining.isNotEmpty ? '\n' : '';
  return '$tag$sep$remaining';
}

String stripMarkup(String text) {
  text = text.replaceAll(_widgetBlock, '');
  text = text.replaceAllMapped(RegexPatterns.codeBlock, (m) => '\n');
  text = text.replaceAll(_tableSeparator, '');
  text = text.replaceAll('|', '  ');
  text = text.replaceAllMapped(RegexPatterns.heading,
      (m) => '${m.group(0)!.replaceFirst(_headingPrefix, "")}\n');
  text =
      text.replaceAllMapped(RegexPatterns.bulletList, (m) => '${m.group(1)}\n');
  text = text.replaceAllMapped(RegexPatterns.blockquote,
      (m) => '${_stripBlockquotePrefix(m.group(0) ?? '')}\n');
  text = text.replaceAll(_horizontalRule, '');
  text = text.replaceAll(_horizontalRuleAny, '');

  text = text.replaceAllMapped(RegexPatterns.link, (m) => m.group(1) ?? '');
  text =
      text.replaceAllMapped(RegexPatterns.boldItalic, (m) => m.group(1) ?? '');
  text = text.replaceAllMapped(RegexPatterns.bold, (m) => m.group(1) ?? '');
  text = text.replaceAllMapped(_markdownItalic, (m) => m.group(1) ?? '');
  text = text.replaceAllMapped(
      RegexPatterns.strikethrough, (m) => m.group(1) ?? '');
  text = text.replaceAllMapped(
      RegexPatterns.inlineCode, (m) => m.group(0)!.replaceAll('`', ''));

  text = text.replaceAll(RegexPatterns.thinking, '');
  text = text.replaceAll(_usingToolLine, '');
  text = text.replaceAll(_emojiChars, '');
  text = text.replaceAll(_multiSpaces, ' ');
  text = text.replaceAll(_multiNewlines, '\n\n');

  return text.trim();
}

String _stripBlockquotePrefix(String text) {
  return text
      .trimRight()
      .split('\n')
      .map((line) => line.replaceFirst(_blockquotePrefix, ''))
      .join('\n');
}

String _stripTrailingHorizontalRule(String text) {
  final m = RegExp(r'(?:^|\n)[ \t]*([*\-_]){3,}[ \t]*$').firstMatch(text);
  if (m != null) {
    return text.substring(0, m.start).trimRight();
  }
  return text;
}
