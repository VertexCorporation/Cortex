import 'package:cortex/chat/messages/tiles/ai/stream_frontier.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('incremental display matches parsing after fragments and corrections', () {
    final timeline = RevealTimeline()..reset('', complete: false);
    addTearDown(timeline.dispose);
    const message = r'İşlem <<<WIDGET:x>>>{}<<<END>>> \(y\) ve $x$';
    for (var i = 1; i <= message.length; i++) {
      final part = message.substring(0, i);
      timeline.accept(part, complete: false);
      timeline.flush();
      expect(timeline.displayText, streamFrontier(part), reason: part);
    }
    timeline.accept('Yeni', complete: false);
    timeline.flush();
    expect(timeline.displayText, 'Yeni');
  });

  test('fragmented equations and metadata never flash at the frontier', () {
    for (final span in [
      r'\(x+1\)', r'\[\frac{1}{2}\]', r'$$x^2$$', r'$x+y$',
      '<<<WIDGET:test>>>{"value":2}<<<END>>>', '<think>', '</think>',
      '*Using web...*', '<function-call>data</function-call>', r'$28{,}27$',
    ]) {
      for (var i = 1; i < span.length; i++) {
        expect(streamFrontier('A '+span.substring(0,i)), 'A ', reason: '$span at $i');
      }
      expect(streamFrontier('A $span'), 'A $span');
    }
    for (final literal in [r'$5, $10 TL', r'\$5', 'x < y', '**hi**', r'`\(x`', r'```tex' '\n' r'\[']) {
      expect(streamFrontier(literal), literal);
    }
  });

  test('edge waits across packets but releases after a stall', () {
    final reveal = RevealTimeline()..reset('geçişe', complete: false, showImmediately: true);
    addTearDown(reveal.dispose);
    reveal.nearLineEnd = true;
    for (final fragment in ['ala', 'alacakar', 'alacakaranlık']) {
      reveal.accept('geçişe $fragment', complete: false);
      for (var i = 0; i < 11; i++) {
        reveal.advance(const Duration(milliseconds: 17));
        expect(reveal.visibleText, 'geçişe');
      }
    }
    reveal.advance(const Duration(milliseconds: 100));
    expect(reveal.visibleText, 'geçişe alacakaranlık');
  });
}
