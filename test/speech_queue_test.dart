import 'dart:async';
import 'dart:typed_data';

import 'package:cortex/chat/services/voice/speech_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('at most one synthesis is prefetched in FIFO order', () async {
    final queue = SpeechQueue();
    final calls = <String>[];
    Future<Uint8List?> synthesize(String text) async {
      calls.add(text);
      return Uint8List.fromList([calls.length]);
    }

    queue.prefetch(1, synthesize);
    expect(calls, isEmpty);
    queue.add('bir');
    queue.add('iki');
    queue.prefetch(1, synthesize);
    queue.prefetch(1, synthesize);
    expect(calls, ['bir']);
    final pending = queue.takeAudio(
      queue.removeFirst(), 1, () => fail('duplicate'),
    );
    queue.prefetch(1, synthesize);
    expect(calls, ['bir', 'iki']);
    expect(await pending, [1]);
    expect(
      await queue.takeAudio(queue.removeFirst(), 1, () => fail('duplicate')),
      [2],
    );
    expect(queue.isEmpty, isTrue);
  });

  test('cancelled synthesis cannot satisfy a repeated sentence', () async {
    final stale = Completer<Uint8List?>();
    final queue = SpeechQueue()
      ..add('tekrar')
      ..prefetch(1, (_) => stale.future)
      ..clear()
      ..add('tekrar');
    expect(queue.length, 1);
    final fresh = queue.takeAudio(
      queue.removeFirst(), 2, () async => Uint8List.fromList([2]),
    );
    stale.complete(Uint8List.fromList([1]));
    expect(await fresh, [2]);
  });

  test('both generation and text must match the buffered audio', () async {
    for (final pair in [('a', 2), ('b', 1)]) {
      final queue = SpeechQueue()
        ..add('a')
        ..prefetch(1, (_) async => Uint8List.fromList([1]));
      final audio = await queue.takeAudio(
        pair.$1, pair.$2, () async => Uint8List.fromList([2]),
      );
      expect(audio, [2]);
    }
  });
}
