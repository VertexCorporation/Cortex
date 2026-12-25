/// One transcript update. Deepgram sends a running best guess and then a
/// settled version of the same span; [isFinal] separates them so the caller
/// can replace rather than append.
///
/// [confidence] is the provider's own confidence for this span (0..1), when
/// the provider reports one — Deepgram publishes it on every alternative,
/// AssemblyAI on every turn. Null means "unknown" (native fallback or a
/// provider payload without the field); consumers must treat it as
/// "cannot judge", never as zero.
class SttResult {
  const SttResult(
    this.text, {
    required this.isFinal,
    this.isEndOfTurn = false,
    this.confidence,
    this.language,
  });

  final String text;
  final bool isFinal;

  /// Provider signal that the user's complete utterance has ended.
  ///
  /// This is intentionally distinct from [isFinal]: Deepgram may finalize a
  /// segment before its endpointing window decides the user is done.
  final bool isEndOfTurn;
  final double? confidence;
  final String? language;
}

/// What the server told us when it minted the realtime-speech window: the
/// provider chosen, the usage session the settlement is booked under, and
/// the daily realtime-voice allowance state as the SERVER sees it. The
/// provider access token deliberately does not appear here — it never leaves
/// this service.
class SttLease {
  const SttLease({
    required this.provider,
    this.sessionId,
    this.allowanceVoiceSeconds,
    this.remainingVoiceSeconds,
    this.reservedVoiceSeconds,
    this.model,
    this.routeId,
  });

  final String provider;
  final String? sessionId;

  /// Daily realtime Voice/Flow allowance for the user's tier, in seconds.
  /// Null when the server predates the allowance contract.
  final int? allowanceVoiceSeconds;

  /// Seconds left in the pool AFTER this window's reservation.
  final int? remainingVoiceSeconds;

  /// Seconds reserved for THIS window.
  final int? reservedVoiceSeconds;
  final String? model;
  final String? routeId;
}

/// How the caller should react to a provider socket that closed on its own.
///
/// Deepgram's close frames are documented ("STT Troubleshooting WebSocket,
/// NET, and DATA Errors"): `1011`/`NET-0000` is a server-side fault, `1011`/
/// `NET-0001` means the client went silent, `1011`/`NET-0002` is the
/// no-audio idle timeout whose close reason carries `no_audio_timeout`, and
/// `1008`/`DATA-0000` means the submitted audio itself could not be decoded.
/// `1002` is a WebSocket protocol error. The class carries the DECISION so
/// VoiceService can pick a reconnect policy without knowing provider
/// internals; `1011` alone is not fatal.
enum SttCloseClass {
  /// Retry the connection: server-side hiccup (NET-0000) or an abnormal
  /// close with no further detail (network drop).
  reconnect,

  /// Retry quickly and keep the line warm: the server said the client went
  /// silent (NET-0001) while our microphone was supposed to be streaming.
  reconnectImmediate,

  /// Retry after an extended backoff: the no-audio idle timeout
  /// (NET-0002 / `no_audio_timeout`) — the connection was idle long enough
  /// that hammering it again immediately buys nothing.
  reconnectExtended,

  /// Retrying the same stream cannot succeed (protocol error `1002`, or
  /// audio the provider cannot decode `1008`/DATA-0000). The session must
  /// end, not reconnect.
  fatal,
}

/// Everything the provider told us about a socket that closed on its own.
class SttCloseInfo {
  const SttCloseInfo({
    required this.provider,
    required this.closeClass,
    this.closeCode,
    this.closeReason,
    this.msgCode,
  });

  /// 'deepgram' or 'assemblyai' — the session that died.
  final String provider;

  /// The WebSocket close status code, when the close frame exposed one.
  final int? closeCode;

  /// The UTF-8 close-reason payload, when the close frame exposed one.
  final String? closeReason;

  /// The provider's diagnostic code for the failure, when one surfaced —
  /// e.g. Deepgram `NET-0002` from the Error message that arrives just
  /// before the close. Null when neither the close frame nor any error
  /// message carried one; [closeClass] still decides the policy.
  final String? msgCode;

  /// The recommended reaction.
  final SttCloseClass closeClass;

  /// True when retrying the same stream cannot succeed — the session must
  /// end rather than reconnect.
  bool get isFatal => closeClass == SttCloseClass.fatal;

  /// Classifies a provider socket close using only what the provider
  /// actually surfaced — no invented detail. Priority: an explicit
  /// `msg_code` from the last Error message (the provider's own code, e.g.
  /// `NET-0002`), then the documented `no_audio_timeout` close-reason
  /// marker, then the raw close status code. Anything unrecognized keeps
  /// the historic behavior: a recoverable close that the caller may
  /// reconnect from.
  static SttCloseClass classify({
    required String provider,
    int? closeCode,
    String? closeReason,
    String? msgCode,
  }) {
    if (provider == 'deepgram') {
      switch (msgCode) {
        case 'NET-0000':
          return SttCloseClass.reconnect;
        case 'NET-0001':
          return SttCloseClass.reconnectImmediate;
        case 'NET-0002':
          return SttCloseClass.reconnectExtended;
      }
      // NET-0002's close reason carries `no_audio_timeout` even when the
      // Error message never made it before the close frame.
      if (closeReason != null && closeReason.contains('no_audio_timeout')) {
        return SttCloseClass.reconnectExtended;
      }
    }
    switch (closeCode) {
      // Protocol error: retrying the same stream cannot fix the handshake.
      case 1002:
        return SttCloseClass.fatal;
      // DATA-0000: the payload could not be decoded as audio — a retry of
      // the same encoder/config fails identically.
      case 1008:
        return SttCloseClass.fatal;
      // A server-side fault the close frame attributes no NET code to.
      case 1011:
        return SttCloseClass.reconnect;
      // Abnormal close with no close frame at all (network drop): the
      // historic reconnect behavior.
      default:
        return SttCloseClass.reconnect;
    }
  }
}
