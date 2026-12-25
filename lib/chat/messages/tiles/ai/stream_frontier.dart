// Only truncate the live suffix. This preserves all activity offsets and
// leaves the stored message, copying and the finalized parser untouched.
final _special = RegExp(r'[`\\$<*]');
final _singleDollar = RegExp(r'(?<!\\)\$(?![\d$])');
final _price = RegExp(r'^\d+(?:[.,]\d*)?\s');
final _functionEnd = RegExp(r'</function(?:-call)?[)>]', caseSensitive: false);
const _tags = [
  '<<<widget:', '<function', '<think', '</think', '<memory', '*using ',
];

String streamFrontier(String text, {int start = 0}) {
  var pos = start;
  while (pos < text.length) {
    final match = _special.firstMatchAfter(text, pos);
    if (match == null) break;
    final i = match.start;
    pos = i + 1;
    final c = text[i];
    if (c == '`') {
      while (pos < text.length && text[pos] == '`') {
        pos++;
      }
      final fence = text.substring(i, pos);
      final end = text.indexOf(fence, pos);
      if (end < 0) return text;
      pos = end + fence.length;
      continue;
    }
    if (c == '<' || c == '*') {
      if (c == '*' && i > 0 && text[i - 1].trim().isNotEmpty) continue;
      final head = text.substring(i, (i + 10).clamp(i, text.length)).toLowerCase();
      if (text.length - i <= head.length &&
          _tags.any((tag) => tag.startsWith(head))) {
        return text.substring(0, i);
      }
      if (head.startsWith('<<<widget:') || head.startsWith('*using ')) {
        final closer = c == '<' ? '<<<END>>>' : '*';
        final end = text.indexOf(closer, pos);
        if (end < 0) return text.substring(0, i);
        pos = end + closer.length;
      } else if (head.startsWith('<function')) {
        final end = _functionEnd.firstMatchAfter(text, pos);
        if (end == null) return text.substring(0, i);
        pos = end.end;
      } else if (head.startsWith('<think') || head.startsWith('</think')) {
        if (text.indexOf('>', pos) < 0) return text.substring(0, i);
      }
      continue;
    }
    if (pos == text.length) return text.substring(0, i);
    if (c == r'\') {
      final next = text[pos++];
      if (next != '(' && next != '[') continue;
      final closer = next == '(' ? r'\)' : r'\]';
      final end = text.indexOf(closer, pos);
      final newline = text.indexOf('\n', pos);
      if (next == '(' && newline >= 0 && (end < 0 || newline < end)) continue;
      if (end < 0) return text.substring(0, i);
      pos = end + 2;
    } else if (text[pos] == r'$') {
      final end = text.indexOf(r'$$', pos + 1);
      if (end < 0) return text.substring(0, i);
      pos = end + 2;
    } else {
      if (text[pos].trim().isEmpty) continue;
      final end = _singleDollar.firstMatchAfter(text, pos);
      final newline = text.indexOf('\n', pos);
      if (newline >= 0 && (end == null || newline < end.start)) continue;
      if (end == null) {
        if (_price.hasMatch(text.substring(pos))) continue;
        return text.substring(0, i);
      }
      pos = end.end;
    }
  }
  return text;
}

extension on RegExp {
  RegExpMatch? firstMatchAfter(String text, int start) =>
      allMatches(text, start).firstOrNull;
}
