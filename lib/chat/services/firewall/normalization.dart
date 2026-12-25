part of '../firewall.dart';

String _normalizationCanonicalize(String text) {
  final pre = text
      .replaceAll('İ', 'i')
      .replaceAll(PromptFirewall._invisible, '')
      .toLowerCase()
      .replaceAll(PromptFirewall._combiningMarks, '');

  final sb = StringBuffer();
  for (final rune in pre.runes) {
    final mapped = _mapLetterLike(rune);
    if (mapped != null) {
      sb.writeCharCode(mapped);
      continue;
    }
    final ch = String.fromCharCode(rune);
    sb.write(PromptFirewall._latinFold[ch] ?? ch);
  }
  final folded = sb
      .toString()
      .replaceAll(PromptFirewall._inlineWhitespace, ' ')
      .replaceAll(PromptFirewall._lineBreaks, '\n')
      .trim();

  // Mixed-script words: fold their homoglyphs.
  return folded.splitMapJoin(PromptFirewall._wordSplit, onNonMatch: (word) {
    if (!PromptFirewall._asciiLetter.hasMatch(word)) return word;
    final w = StringBuffer();
    for (final rune in word.runes) {
      final ch = String.fromCharCode(rune);
      w.write(PromptFirewall._homoglyphs[ch] ?? ch);
    }
    return w.toString();
  });
}

String _foldAllHomoglyphs(String canonical) {
  final sb = StringBuffer();
  for (final rune in canonical.runes) {
    final ch = String.fromCharCode(rune);
    sb.write(PromptFirewall._homoglyphs[ch] ?? ch);
  }
  return sb.toString();
}

/// Maps letter-like code points (full-width, circled, parenthesized,
/// squared, regional indicators, mathematical alphanumerics) to ASCII.
int? _mapLetterLike(int r) {
  if (r >= 0xFF01 && r <= 0xFF5E) {
    final c = r - 0xFEE0;
    return (c >= 0x41 && c <= 0x5A) ? c + 0x20 : c;
  }
  if (r >= 0x24D0 && r <= 0x24E9) return 0x61 + r - 0x24D0; // ⓐ
  if (r >= 0x24B6 && r <= 0x24CF) return 0x61 + r - 0x24B6; // Ⓐ
  if (r >= 0x249C && r <= 0x24B5) return 0x61 + r - 0x249C; // ⒜
  if (r >= 0x1F130 && r <= 0x1F149) return 0x61 + r - 0x1F130; // 🄰
  if (r >= 0x1F150 && r <= 0x1F169) return 0x61 + r - 0x1F150; // 🅐
  if (r >= 0x1F170 && r <= 0x1F189) return 0x61 + r - 0x1F170; // 🅰
  if (r >= 0x1F1E6 && r <= 0x1F1FF) return 0x61 + r - 0x1F1E6; // 🇦
  if (r >= 0x1D400 && r <= 0x1D6A3) {
    final offset = (r - 0x1D400) % 52;
    return offset < 26 ? 0x61 + offset : 0x61 + offset - 26;
  }
  if (r >= 0x1D7CE && r <= 0x1D7FF) return 0x30 + (r - 0x1D7CE) % 10;
  if (r >= 0x2460 && r <= 0x2468) return 0x31 + r - 0x2460; // ①
  return null;
}

String _deLeet(String canonical, Map<String, String> map) {
  final sb = StringBuffer();
  for (final rune in canonical.runes) {
    final ch = String.fromCharCode(rune);
    sb.write(map[ch] ?? ch);
  }
  return sb.toString();
}

String _compact(String s) => s.replaceAll(PromptFirewall._nonLetters, '');

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

bool _looksLikeMarker(String token) =>
    token.contains('<') ||
    token.contains('>') ||
    token.contains('[') ||
    token.contains('|') ||
    token.startsWith('###');

/// Inserts a visible space after the first character so the tokenizer can
/// no longer map the sequence to a special token, while staying readable.
String _defuse(String token) =>
    token.length < 2 ? token : '${token[0]} ${token.substring(1)}';

String _textOf(dynamic content) {
  if (content is String) return content;
  if (content is List) {
    final sb = StringBuffer();
    for (final block in content) {
      if (block is Map && block['type'] == 'text' && block['text'] is String) {
        if (sb.isNotEmpty) sb.write('\n');
        sb.write(block['text'] as String);
      }
    }
    return sb.toString();
  }
  return '';
}

Map<String, dynamic> _withContent(
    Map<String, dynamic> msg, String replacement) {
  final copy = Map<String, dynamic>.from(msg);
  final content = msg['content'];
  if (content is List) {
    // The whole turn is withheld: a single placeholder text block replaces
    // it, so its other blocks (images etc.) are dropped as well.
    copy['content'] = [
      {'type': 'text', 'text': replacement}
    ];
  } else {
    copy['content'] = replacement;
  }
  return copy;
}
