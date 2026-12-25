import '../stt/models.dart';

/// The caller supplies jitter in milliseconds from the session clock.
Duration speechReconnectDelay(
  SttCloseClass kind,
  int attempt, {
  required int jitter,
}) {
  switch (kind) {
    case SttCloseClass.reconnectImmediate:
      return Duration(milliseconds: 250 + jitter);
    case SttCloseClass.reconnectExtended:
      final total = 2000 + jitter * 4 + (attempt - 1) * 1000;
      return Duration(milliseconds: total > 6000 ? 6000 : total);
    case SttCloseClass.reconnect:
      final base = 500 * (1 << (attempt - 1));
      final total = base + jitter;
      return Duration(milliseconds: total > 3000 ? 3000 : total);
    case SttCloseClass.fatal:
      return Duration.zero; // callers never reconnect on fatal
  }
}

int speechRecycleDelaySeconds(int window) {
  assert(window > 0, 'a lease never reserves a non-positive window');
  return window > 10 ? window - 10 : window;
}
