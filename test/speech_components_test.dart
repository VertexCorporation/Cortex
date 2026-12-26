import 'dart:typed_data';

import 'package:cortex/chat/services/stt/models.dart';
import 'package:cortex/chat/services/stt/pcm.dart';
import 'package:cortex/chat/services/voice/connection_policy.dart';
import 'package:cortex/chat/services/voice/speech_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PCM drains the captured prefix once without waiting for a live frame', () {
    final pending = PendingPcm(maxBytes: 6);
    final frame = Uint8List.fromList([1, 2]);
    pending.add(Uint8List(0));
    pending.add(frame);
    frame[0] = 3;
    pending.add(frame);
    pending.add(Uint8List(4)); // Cannot fit a whole frame.
    pending.add(Uint8List(2)); // Never splice a later frame onto a gap.
    final sent = <int>[];
    expect(pending.flush(sent.addAll), 2);
    expect(pending.flush(sent.addAll), 0);
    expect(sent, [1, 2, 3, 2]);
  });

  test('closing capture discards old PCM and resets its bounds', () {
    final pending = PendingPcm(maxChunks: 1);
    pending.add(Uint8List.fromList([1, 2]));
    pending.clear();
    pending.add(Uint8List.fromList([3, 4]));
    pending.add(Uint8List.fromList([5, 6]));
    final sent = <int>[];
    expect(pending.flush(sent.addAll), 1);
    expect(sent, [3, 4]);
  });

  test('first audio can start during a continuous Turkish clause', () {
    const clause = 'İstanbul sokaklarında yürürken duyduğun sesler,';
    expect(firstSpeechBoundary('$clause bir'), clause.length);
    expect(firstSpeechBoundary('a' * 100), isNull);
    expect(firstSpeechBoundary('Çok kısa, bekle'), isNull);
    final stream = 'uzun cümle ' * 15;
    final cut = firstSpeechBoundary(stream)!;
    expect(stream[cut], ' ');
    expect(cut, inInclusiveRange(42, 82));
  });

  test('PCM accepts unaligned views and ignores an incomplete sample', () {
    final bytes = Uint8List.fromList([9, 0, 64, 0]);
    final view = Uint8List.view(bytes.buffer, 1, 3);
    expect(pcmPeakOf(view), 0.5);
    expect(pcmLevelOf(view), 1);
    for (final input in [Uint8List(0), Uint8List(1), Uint8List(10)]) {
      expect(pcmPeakOf(input), 0);
      expect(pcmLevelOf(input), 0);
    }
    expect(pcmPeakOf(Uint8List.fromList([0, 128])), 1);
  });

  test('only complete hidden spans are removed from streamed speech', () {
    const hidden = '<think>hidden\ntext</think>: <memory>abc</memory>'
        '<tool_call>{}</tool_call> <function>data</function> ';
    expect(cleanSpeechText('$hidden**Merhaba**'), '**Merhaba**');
    expect(speakableText('$hidden**Merhaba**'), 'Merhaba');
    expect(cleanSpeechText('a<think>pending'), 'a<think>pending');
    expect(speakableText('a```code\nb'), 'a\nb');
  });

  test('sentence queue retains exact punctuation and incomplete tail', () {
    final spoken = <String>[];
    final tail = splitSpeechSentences(
      '```Sayı 3.14.\nİyi misin? はい。 Devam',
      spoken.add,
    );
    expect(spoken, ['Sayı 3.14.', 'İyi misin?', 'はい。']);
    expect(tail, ' Devam');
    expect(splitSpeechSentences('$tail!', spoken.add), isEmpty);
    expect(spoken.last, 'Devam!');
    expect(adaptiveSplitIndex('a' * 250), isNull);
    expect(adaptiveSplitIndex('${'a' * 42} son'), 42);
  });

  test('all reconnect classes have deterministic bounds', () {
    int ms(SttCloseClass kind, int attempt, int jitter) =>
        speechReconnectDelay(kind, attempt, jitter: jitter).inMilliseconds;
    expect(ms(SttCloseClass.fatal, 1, 0), 0);
    expect(ms(SttCloseClass.reconnectImmediate, 3, 249), 499);
    expect(ms(SttCloseClass.reconnectExtended, 1, 249), 2996);
    expect(ms(SttCloseClass.reconnectExtended, 6, 249), 6000);
    expect(ms(SttCloseClass.reconnect, 2, 100), 1100);
    expect(ms(SttCloseClass.reconnect, 4, 0), 3000);
  });
}
