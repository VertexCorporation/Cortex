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
