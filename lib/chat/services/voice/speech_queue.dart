import 'dart:collection';
import 'dart:typed_data';

/// FIFO of speakable sentences with one speculative synthesis.
/// An identical sentence after an interruption belongs to a new generation.
class SpeechQueue {
  final _sentences = Queue<String>();
  ({String text, int generation, Future<Uint8List?> audio})? _next;

  int get length => _sentences.length;
  bool get isEmpty => _sentences.isEmpty;
  bool get isNotEmpty => _sentences.isNotEmpty;

  void add(String text) => _sentences.addLast(text);
  String removeFirst() => _sentences.removeFirst();

  void prefetch(
    int generation,
    Future<Uint8List?> Function(String text) synthesize,
  ) {
    if (_next != null || isEmpty) return;
    final text = _sentences.first;
    _next = (text: text, generation: generation, audio: synthesize(text));
  }

  Future<Uint8List?> takeAudio(
    String text,
    int generation,
    Future<Uint8List?> Function() synthesize,
  ) {
    final next = _next;
    final audio = next != null &&
            next.text == text &&
            next.generation == generation
        ? next.audio
        : synthesize();
    discardAudio();
    return audio;
  }

  void discardAudio() => _next = null;

  void clear() {
    _sentences.clear();
    discardAudio();
  }
}
