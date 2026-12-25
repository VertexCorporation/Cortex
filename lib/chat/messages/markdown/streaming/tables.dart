part of '../streaming.dart';

/// One line of [text]: [content] excludes the `\r?\n` terminator (a single
/// trailing `\r` is stripped as well — the finalized patterns treat it as
/// line noise) and offsets map 1:1 onto the original string.
class _TableLine {
  const _TableLine(this.start, this.content);

  final int start;
  final String content;

  int get end => start + content.length;
}

List<_TableLine> _tableLines(String text) {
  final lines = <_TableLine>[];
  var start = 0;
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) == 0x0A) {
      lines.add(_TableLine(start, _stripCr(text, start, i)));
      start = i + 1;
    }
  }
  lines.add(_TableLine(start, _stripCr(text, start, text.length)));
  return lines;
}

String _stripCr(String text, int start, int end) {
  if (end > start && text.codeUnitAt(end - 1) == 0x0D) end--;
  return text.substring(start, end);
}

/// Length (0, 1 or 2) of the `\r?\n` terminator starting at [at].
int _terminatorLength(String text, int at) {
  if (at >= text.length) return 0;
  if (text.codeUnitAt(at) == 0x0A) return 1;
  if (text.codeUnitAt(at) == 0x0D &&
      at + 1 < text.length &&
      text.codeUnitAt(at + 1) == 0x0A) {
    return 2;
  }
  return 0;
}

/// Offsets of the pipes that are NOT escaped — an escaped `\|` is cell
/// content and never a delimiter.
List<int> _unescapedPipes(String line) {
  final pipes = <int>[];
  var backslashes = 0;
  for (var i = 0; i < line.length; i++) {
    final c = line.codeUnitAt(i);
    if (c == 0x5C) {
      backslashes++;
      continue;
    }
    if (c == 0x7C && backslashes % 2 == 0) pipes.add(i);
    backslashes = 0;
  }
  return pipes;
}

/// Number of cells implied by the unescaped pipe structure, matching how
/// the finalized renderer splits the row: every pipe after the leading one
/// delimits a cell, and a trailing pipe only terminates the last one.
int _columnCount(String line) {
  final pipes = _unescapedPipes(line);
  if (pipes.isEmpty) return 0;
  return _endsWithUnescapedPipe(line) ? pipes.length - 1 : pipes.length;
}

/// True when the line ends with a pipe that is not escaped (trailing
/// spaces/tabs are allowed after it, as the row grammar permits).
bool _endsWithUnescapedPipe(String line) {
  final cut = _withoutTrailingSpace(line);
  if (cut == 0 || line.codeUnitAt(cut - 1) != 0x7C) return false;
  return _backslashRunBefore(line, cut) % 2 == 0;
}

/// True when the line ends in a lone (odd-run) backslash: a pipe appended
/// now would only become an escaped literal `\|`, never a row closer.
bool _endsWithOddBackslash(String line) {
  return _backslashRunBefore(line, _withoutTrailingSpace(line)) % 2 == 1;
}

int _withoutTrailingSpace(String line) {
  var end = line.length;
  while (end > 0 &&
      (line.codeUnitAt(end - 1) == 0x20 || line.codeUnitAt(end - 1) == 0x09)) {
    end--;
  }
  return end;
}

int _backslashRunBefore(String line, int at) {
  var slashes = 0;
  for (var i = at - 1; i >= 0 && line.codeUnitAt(i) == 0x5C; i--) {
    slashes++;
  }
  return slashes;
}

/// [_maskCompleted] plus the bodies of fences that are still OPEN at the
/// end of the text: provisional table detection must never fire inside
/// streamed code content.
String _maskForTables(String text) {
  var masked = _maskCompleted(text);
  var inFence = false;
  String? run;
  var openerStart = -1;
  for (final line in _tableLines(masked)) {
    if (inFence) {
      if (line.content.trim() == run) {
        inFence = false;
        run = null;
      }
      continue;
    }
    final m = _fenceLine.firstMatch(line.content);
    if (m == null) continue;
    inFence = true;
    run = m.group(1);
    openerStart = line.start;
  }
  if (inFence && openerStart >= 0 && openerStart < masked.length) {
    masked = masked.replaceRange(
        openerStart, masked.length, '\u0000' * (masked.length - openerStart));
  }
  return masked;
}

/// Provisional table completion — the table counterpart of the paired
/// delimiter closers above. Two mutually exclusive situations:
///  * a table already has its separator, so only the frontier row may be
///    missing its closing pipe ([_growStreamingTable]);
///  * no separator exists yet, and a chain of pipe-led lines reaching the
///    frontier is given one after its header line ([_startProvisionalTable]).
/// Only the missing structure is ever appended/inserted, and a synthesis is
/// kept only when the finalized [RegexPatterns.table] itself accepts it.
/// Every no-op returns [text] unchanged (same instance).
String _completeStreamingTables(String text) {
  if (!text.contains('|')) return text;
  try {
    final masked = _maskForTables(text);
    final grown = _growStreamingTable(text, masked);
    if (!identical(grown, text)) return grown;
    return _startProvisionalTable(text, masked);
  } catch (_) {
    // Never throws: on any unexpected failure render exactly as before.
    return text;
  }
}

/// A completed table (its separator has arrived) absorbing the row that is
/// still being typed: a single unterminated pipe-led line at the very end
/// of the text gains one closing pipe. Pure append.
String _growStreamingTable(String text, String masked) {
  final matches = RegexPatterns.table.allMatches(masked).toList();
  if (matches.isEmpty) return text;
  final rest = masked.substring(matches.last.end);
  if (rest.isEmpty) return text; // fully complete: byte-identical no-op
  if (rest.contains('\n') || rest.contains('\r')) {
    return text; // the table already ended; later content is not a row
  }
  if (!_tableRowOpen.hasMatch(rest)) return text;
  if (_endsWithUnescapedPipe(rest)) return text;
  if (_endsWithOddBackslash(rest)) return text;
  final grown = '$text|';
  final after = RegexPatterns.table.allMatches(grown).toList();
  if (after.isEmpty || after.last.end != grown.length) return text;
  return grown;
}

/// No separator yet: when the text ends with a contiguous chain of pipe-led
/// lines — the header plus any rows typed so far — insert the separator row
/// right after the header line and close the frontier row, so the unchanged
/// table pipeline renders it immediately. The chain must reach the very end
/// of the text: a blank or prose line anywhere means the model moved on and
/// the whole region stays literal (an unfinished table can never swallow a
/// following paragraph).
String _startProvisionalTable(String text, String masked) {
  final lines = _tableLines(masked);
  var frontierIdx = lines.length - 1;
  // A text that ends in a terminator contributes an empty final segment;
  // that is the frontier's line break, not a line.
  if (lines[frontierIdx].content.isEmpty) {
    frontierIdx--;
    if (frontierIdx < 0) return text;
  }
  var idx = frontierIdx;
  var sawSeparator = false;
  while (idx >= 0) {
    final content = lines[idx].content;
    if (content.isEmpty) break; // blank line: the chain is abandoned
    if (!_tableRowOpen.hasMatch(content)) break; // prose: not a row
    if (_tableSeparatorLine.hasMatch(content)) {
      sawSeparator = true; // finalized territory — never synthesize
      break;
    }
    idx--;
  }
  if (sawSeparator) return text;
  final headerIdx = idx + 1;
  if (headerIdx > frontierIdx) return text; // no chain at the frontier
  final header = lines[headerIdx];
  final frontier = lines[frontierIdx];
  // A single cell is not "clearly a table": `|x|` math prose and a lone
  // `| Foo |` must stay literal until the separator settles the question.
  if (_columnCount(header.content) < 2) return text;
  // Rows the model already finished keep their closing pipes — the
  // provisional layer never rewrites a completed line.
  for (var i = headerIdx; i < frontierIdx; i++) {
    if (!_endsWithUnescapedPipe(lines[i].content)) return text;
  }
  if (_tableSeparatorLike.hasMatch(frontier.content)) return text;
  if (_endsWithOddBackslash(frontier.content)) return text;
  final needsClose = !_endsWithUnescapedPipe(frontier.content);
  if (needsClose && frontier.end != text.length) {
    return text; // the frontier line is already terminated: nothing to add
  }
  if (needsClose) {
    // A sentence being typed ends in punctuation; a cell being typed does
    // not. Keeps line-start math prose like `|x| is the value of x.` from
    // taking the table shape while it is still the frontier.
    final cut = _withoutTrailingSpace(frontier.content);
    final c = cut == 0 ? 0 : frontier.content.codeUnitAt(cut - 1);
    if (c == 0x2E || c == 0x21 || c == 0x3F) return text; // . ! ?
  }
  final separator = '|${'---|' * _columnCount(header.content)}\n';
  final insertAt = header.end + _terminatorLength(text, header.end);
  final headerIsFrontier = headerIdx == frontierIdx;
  final terminator =
      insertAt > header.end ? text.substring(header.end, insertAt) : '\n';
  var out = text.substring(0, header.end) +
      (headerIsFrontier && needsClose ? '|' : '') +
      terminator +
      separator;
  if (!headerIsFrontier) {
    out += text.substring(insertAt);
    if (needsClose) out += '|';
  }
  final matches = RegexPatterns.table.allMatches(out).toList();
  if (matches.isEmpty ||
      matches.last.end != out.length ||
      matches.last.start != header.start) {
    return text;
  }
  return out;
}
