import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show CharacterRange;

import 'stream_frontier.dart';

/// A time-based queue. Words enter layout together so the end of a word
/// cannot push its already painted prefix down onto the next line.
/// Positions are UTF-16 offsets, advanced only at grapheme boundaries.
class RevealTimeline extends ChangeNotifier {
  static const fadeMilliseconds = 280.0;
  final ValueNotifier<double> clock = ValueNotifier(0);
  String sourceText = '';
  int revealedLength = 0;
  bool networkComplete = false;
  double _lastRevealAt = -fadeMilliseconds;
  double _catchUpRate = 0;
  double _credit = 0;
  double _rate = 0;
  double? _waitingSince;
  double _lastInput = 0;
  // Layout feedback is read on the next tick, never notified during layout.
  bool nearLineEnd = false;
  int _syntaxStart = 0;
  int _displayEnd = -1;
  String _display = '';

  String get displayText {
    if (visualComplete) return visibleText;
    if (_displayEnd == revealedLength) return _display;
    final raw = visibleText;
    _display = streamFrontier(raw, start: _syntaxStart);
    // Revisit only the unresolved suffix. Retain the first backtick as
    // context for an open inline code span or a growing multiline fence.
    final code = _display.indexOf('`', _syntaxStart);
    _syntaxStart = code < 0 ? _display.length : code;
    _displayEnd = revealedLength;
    return _display;
  }

  void _invalidateDisplay() {
    _syntaxStart = 0;
    _displayEnd = -1;
    _display = '';
  }

  static final _word = RegExp(r'(?:[ \t]+|(?<![^\s<>]))[^\s<>\u3000-\u9fff]{1,36}(?=\s|[<>]|$)');

  int generation = 0;
  late CharacterRange _cursor = CharacterRange('');

  int get pendingLength => sourceText.length - revealedLength;
  String get visibleText => sourceText.substring(0, revealedLength);
  // A bounded look-ahead uses only the received, unrevealed suffix.
  static final _command = RegExp(r'\\[A-Za-z]+');
  String get layoutHint {
    if (pendingLength == 0 || displayText.length < revealedLength) return '';
    final tail = sourceText.substring(
      revealedLength,
      math.min(sourceText.length, revealedLength + 48),
    );
    if (tail.startsWith('\n') ||
        tail.startsWith(r'\[') ||
        tail.startsWith(r'$$')) {
      return '\n';
    }
    final word = RegExp(r'^[ \t]*[^\s<>]+').firstMatch(tail)?.group(0) ?? '';
    return word
        .replaceAllMapped(
          _command,
          (m) => switch (m[0]) {
            r'\frac' || r'\sqrt' => '∑x',
            r'\int' => '∫',
            _ => 'α',
          },
        )
        .replaceAll(RegExp(r'[{}_^$]'), '');
  }

  bool get isSettled => clock.value - _lastRevealAt >= fadeMilliseconds;
  bool get visualComplete => networkComplete && pendingLength == 0 && isSettled;
  bool get needsFrames => pendingLength > 0 || !isSettled;

  void reset(
    String text, {
    required bool complete,
    bool showImmediately = false,
  }) {
    _invalidateDisplay();
    generation++;
    nearLineEnd = false;
    _lastInput = 0;
    _credit = _rate = 0;
    _waitingSince = null;
    _catchUpRate = 0;
    sourceText = text;
    networkComplete = complete;
    revealedLength = showImmediately ? text.length : 0;
    _lastRevealAt = -fadeMilliseconds;
    clock.value = 0;
    _resetCursor();
    notifyListeners();
  }

  void accept(String text, {required bool complete}) {
    if (text == sourceText && complete == networkComplete) return;
    _catchUpRate = 0;
    _lastInput = clock.value;
    // Final trimRight/memory cleanup must never flush the unseen suffix.
    final appended = text.startsWith(sourceText);
    final stableBoundary = appended && revealedLength < sourceText.length;
    if (!appended) {
      _invalidateDisplay();
      int shared = 0;
      while (shared < text.length &&
          shared < revealedLength &&
          text.codeUnitAt(shared) == sourceText.codeUnitAt(shared)) {
        shared++;
      }
      revealedLength = shared;
      _waitingSince = null;
      _credit = 0;
    }
    sourceText = text;
    networkComplete = complete;
    if (stableBoundary) {
      // Appending cannot change a boundary inside the buffered prefix.
      _cursor = CharacterRange.at(sourceText, revealedLength);
    } else {
      final prior = revealedLength;
      _resetCursor();
      if (revealedLength < prior) _invalidateDisplay();
    }
    notifyListeners();
  }

  void _resetCursor() {
    // Include the final cluster again: a network fragment can extend an emoji
    // or combining sequence that was already received.
    if (revealedLength == sourceText.length || revealedLength == 0) {
      _cursor = CharacterRange.at(sourceText, revealedLength);
      return;
    }
    final range = CharacterRange(sourceText);
    var safeEnd = 0;
    while (range.moveNext()) {
      final end = range.stringBeforeLength + range.current.length;
      if (end > revealedLength) break;
      safeEnd = end;
    }
    revealedLength = safeEnd;
    _cursor = CharacterRange.at(sourceText, revealedLength);
  }

  // Carry fractional work between ticks. When a complete word enters early,
  // pay for its graphemes on the next ticks instead of rounding every frame up.
  void advance(Duration delta) {
    final ms = (delta.inMicroseconds / 1000).clamp(0.0, 100.0);
    if (ms <= 0) return;
    final wasComplete = visualComplete;
    final wasSettled = isSettled;
    clock.value += ms;
    final before = revealedLength;
    if (pendingLength > 0) {
      if (networkComplete && _catchUpRate == 0 && pendingLength > 100) {
        _catchUpRate = math.min(pendingLength / .65, 590.0 + pendingLength / 2.4);
      }
      final target = 27.0 + math.min(pendingLength * 1.7, 165.0 + pendingLength * .45);
      final weight = 1 - math.exp(-ms / 95);
      _rate = _rate == 0 || wasSettled ? target : _rate + (target - _rate) * weight;
      final rate = _catchUpRate > 0 ? _catchUpRate : _rate;
      _credit += rate * ms / 1000;
      while (pendingLength > 0 && _credit > 0) {
        final word = _word.matchAsPrefix(sourceText, revealedLength);
        if (!networkComplete && word?.end == sourceText.length &&
            revealedLength > 0) {
          // Give split network tokens a short window to finish a word.
          _waitingSince ??= clock.value;
          final grace = pendingLength <= 5 ? 235.0 : 115.0;
          // A word can grow across several packets. At the line edge
          // restart the idle timer per packet, with a hard latency cap.
          final elapsed = clock.value - _waitingSince!;
          final hold = nearLineEnd
              ? elapsed < 620 && clock.value - _lastInput < 270
              : elapsed < grace;
          if (hold) {
            _credit = math.min(_credit, 1.0);
            break;
          }
        }
        _waitingSince = null;
        final end = word?.end ?? revealedLength + 1;
        var cost = 0;
        while (revealedLength < end && _cursor.moveNext()) {
          revealedLength = _cursor.stringBeforeLength + _cursor.current.length;
          cost++;
        }
        if (cost == 0) break;
        _credit -= math.min(cost, 9);
      }
      if (revealedLength != before) _lastRevealAt = clock.value;
      if (pendingLength == 0) {
        _credit = _catchUpRate = 0;
        _waitingSince = null;
      }
    }
    if (revealedLength != before || wasComplete != visualComplete || wasSettled != isSettled) {
      notifyListeners();
    }
  }

  void flush() {
    _credit = _rate = 0;
    _waitingSince = null;
    _catchUpRate = 0;
    revealedLength = sourceText.length;
    _lastRevealAt = clock.value - fadeMilliseconds;
    _resetCursor();
    notifyListeners();
    // Also repaint active glyphs without waiting for another frame.
    clock.value += 0.001;
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }
}
