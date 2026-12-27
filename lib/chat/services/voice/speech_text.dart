import 'dart:math' as math;

const speechSegmentMinimum = 42;
const _speechSegmentMaximum = 220;

// The order matters when markup is nested. Compile once for all stream chunks.
final _hiddenMarkup = [
  RegExp(r'<function[\s\S]*?</function>[\s:]*'),
  RegExp(r'<function[\s\S]*?>[\s:]*'),
  RegExp(r'<tool_call>[\s\S]*?</tool_call>[\s:]*'),
  RegExp(r'<memory>[\s\S]*?</memory>[\s:]*'),
  RegExp(r'<think>[\s\S]*?</think>[\s:]*'),
];
final _sentenceEnd = RegExp(r'[.?!：。](?=\s|$)');
final _whitespace = RegExp(r'\s');
final _codeFence = RegExp(r'```.*');

String cleanSpeechText(String text) {
  for (final pattern in _hiddenMarkup) {
    text = text.replaceAll(pattern, '');
  }
  return text;
}

String speakableText(String text) =>
    cleanSpeechText(text).replaceAll(_codeFence, '').replaceAll('*', '');

/// Emit complete sentences in order and leave an unfinished tail buffered.
/// A decimal point in a number is not a boundary.
String splitSpeechSentences(String text, void Function(String) emit) {
  text = text.replaceAll('```', '');
  var start = 0;
  for (final match in _sentenceEnd.allMatches(text)) {
    final sentence = text.substring(start, match.end).trim();
    start = match.end;
    if (sentence.isNotEmpty) emit(sentence);
  }
  return text.substring(start);
}

// Start a long, uninterrupted sentence without waiting for a stream pause.
// Prefer punctuation, otherwise leave the last word for the next packet.
int? firstSpeechBoundary(String text) {
  const firstClauseMinimum = 24;
  if (text.length <= firstClauseMinimum) return null;
  final limit = math.min(text.length, 58);
  final prefix = text.substring(0, limit);
  final clause = prefix.lastIndexOf(RegExp(r'[,;:،，]\s'));
  if (clause + 1 >= firstClauseMinimum) return clause + 1;
  if (text.length < 58) return null;
  final gap = prefix.lastIndexOf(_whitespace);
  return gap >= speechSegmentMinimum ? gap : null;
}

int? adaptiveSplitIndex(String text) {
  if (text.length < speechSegmentMinimum) return null;
  final limit = math.min(text.length, _speechSegmentMaximum);
  final bounded = text.substring(0, limit);
  final whitespace = bounded.lastIndexOf(_whitespace);
  if (whitespace < speechSegmentMinimum) return null;
  return whitespace;
}
