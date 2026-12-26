import 'dart:math' as math;
import 'dart:typed_data';

/// Peak absolute sample of a little-endian 16-bit PCM chunk, subsampled
/// (every 4th sample) — a silence witness does not need every sample.
/// Feeds the capture health report; see the field docs for why the PCM itself is
/// the only trustworthy witness against vendor `[mute]` log labels.
double pcmPeakOf(Uint8List chunk) {
  final byteCount = chunk.lengthInBytes;
  if (byteCount < 2) return 0.0;
  final bytes = ByteData.view(chunk.buffer, chunk.offsetInBytes, byteCount);
  var peak = 0.0;
  for (var i = 0; i + 1 < byteCount; i += 8) {
    final normalised = (bytes.getInt16(i, Endian.little) / 32768.0).abs();
    if (normalised > peak) peak = normalised;
  }
  return peak;
}

/// RMS of a little-endian 16-bit PCM chunk, normalised to 0..1 and eased so
/// the meter responds the way the on-device one does.
double pcmLevelOf(Uint8List chunk) {
  final int byteCount = chunk.lengthInBytes;
  final int sampleCount = byteCount ~/ 2;
  if (sampleCount == 0) return 0.0;

  // The recorder can hand us views whose byte offset is odd (seen live as
  // "Offset (5) must be a multiple of BYTES_PER_ELEMENT"), which
  // asInt16List rejects outright and took the whole app down with it.
  // ByteData reads are alignment-agnostic, so walk the samples directly
  // instead of slicing an Int16 view.
  final bytes = ByteData.view(chunk.buffer, chunk.offsetInBytes, byteCount);
  var sum = 0.0;
  for (var i = 0; i < sampleCount; i++) {
    final normalised = bytes.getInt16(i * 2, Endian.little) / 32768.0;
    sum += normalised * normalised;
  }
  final rms = math.sqrt(sum / sampleCount);
  return (rms * 3.0).clamp(0.0, 1.0);
}

/// Keep the beginning of speech while a socket opens. Recorder frame sizes
/// vary by device. Bound both the bytes and the number of retained objects.
class PendingPcm {
  PendingPcm({this.maxBytes = 320000, this.maxChunks = 500});

  final int maxBytes;
  final int maxChunks;
  final List<Uint8List> _chunks = [];
  int get length => _chunks.length;
  int _bytes = 0;
  bool _full = false;

  void add(Uint8List chunk) {
    if (_full || chunk.length < 2) return;
    if (_chunks.length >= maxChunks || _bytes + chunk.length > maxBytes) {
      _full = true;
      return;
    }
    // A recorder may reuse its backing store on the next callback.
    _chunks.add(Uint8List.fromList(chunk));
    _bytes += chunk.length;
  }

  int flush(void Function(Uint8List) send) {
    final count = _chunks.length;
    for (final chunk in _chunks) {
      send(chunk);
    }
    clear();
    return count;
  }

  void clear() {
    _chunks.clear();
    _bytes = 0;
    _full = false;
  }
}
