part of '../stt_remote.dart';

/// Parses the server's `voice` allowance block from a mint response.
/// Null values everywhere when the server predates the allowance contract.
Map<String, int?>? _readVoiceFields(Map<String, dynamic>? data) {
  final voice = data?['voice'];
  if (voice is! Map) return null;
  int? read(String key) {
    final value = voice[key];
    return value is num ? value.round() : null;
  }

  return {
    'allowanceSeconds': read('allowanceSeconds'),
    'remainingSeconds': read('remainingSeconds'),
    'reservedSeconds': read('reservedSeconds'),
  };
}

bool _errorsIsDailyVoiceLimitRefusal(
  int? statusCode,
  Map<String, dynamic>? body,
) {
  return statusCode == 403 && body?['error'] == 'voice_daily_limit';
}

String _errorsMintRefusalCode(String provider, int? statusCode) {
  final status = statusCode ?? 0;
  final String suffix;
  switch (status) {
    case 401:
      suffix = '401';
    case 403:
      suffix = '403';
    case >= 500 && <= 599:
      suffix = '5XX';
    default:
      suffix = '$status';
  }
  return '${provider.toUpperCase()}_MINT_HTTP_$suffix';
}

String _errorsRefusalBodyPreview(dynamic rawBody, [int limit = 160]) {
  final decoded = decodeSpeechTokenResponse(rawBody);
  if (decoded != null) {
    final error = decoded['error'];
    if (error is String) return _collapseForReport(error, limit);
    return 'unrecognized error object';
  }
  return _collapseForReport(rawBody?.toString() ?? '', limit);
}

  String _collapseForReport(String text, int limit) {
    final redacted = text
        .replaceAll(
          RegExp(r'''(?:Bearer|Token)\s+[^\s<>"']+''', caseSensitive: false),
          '[credential redacted]',
        )
        .replaceAll(
          RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
          '[JWT redacted]',
        )
        .replaceAll(
          RegExp(
            r'''(?:access_token|token|api[_-]?key|authorization|x-firebase-appcheck)["']*\s*[:=]\s*["']?[^\s<>"',}]+''',
            caseSensitive: false,
          ),
          '[credential redacted]',
        );
    final collapsed = redacted.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= limit) return collapsed;
    return collapsed.substring(0, limit);
  }

bool _errorsKeepAliveDue({
  required String? provider,
  required DateTime? lastAudioSentAt,
  required DateTime now,
  Duration interval = RemoteSttService.keepAliveInterval,
}) {
  // Only Deepgram's documented keep-alive protocol is implemented here;
  // AssemblyAI's streaming protocol is different, and sending Deepgram's
  // frame to it would be an invented assumption.
  if (provider != 'deepgram') return false;
  if (lastAudioSentAt == null) return true;
  return now.difference(lastAudioSentAt) >= interval;
}

extension _RemoteSttServiceErrors on RemoteSttService {
  /// A provider socket died on its own. With a LIVE microphone the capture
  /// is recoverable: the recorder keeps streaming (chunks buffer into
  /// [_pending] while the socket is down) and the caller reconnects the
  /// socket alone — tearing down the mic would throw away the user's
  /// opening words. Without a live mic there is nothing to preserve, so
  /// everything is swept as before.
  void _handleUnexpectedSocketDeath(
    int epoch,
    SttCloseInfo info,
    void Function(SttCloseInfo info)? onClosed,
  ) {
    if (epoch != _epoch) return;
    _stopKeepAlive();
    onClosed?.call(info);
    if (!isMicLive) {
      unawaited(stop());
    }
  }

  String _errorsHealthLine() {
    final now = DateTime.now();
    String ago(DateTime? at) =>
        at == null ? 'never' : '${now.difference(at).inMilliseconds}ms ago';
    // Read-and-reset: the peak covers the window since the previous health
    // line, so it answers "was the PCM itself alive", not "ever".
    final peakPct = (_peakSinceHealth * 100).round();
    _peakSinceHealth = 0.0;
    final socket = _socket;
    final socketState = switch (socket?.readyState) {
      WebSocket.open => 'open',
      WebSocket.connecting => 'connecting',
      WebSocket.closing => 'closing',
      WebSocket.closed => 'closed',
      _ => 'none',
    };
    return 'socket=$socketState provider=${_provider ?? 'n/a'} '
        'mic=${isMicLive ? 'live' : 'down'} recorder=${_recorderState ?? 'unknown'} '
        'lastFrame=${ago(_lastMicFrameAt)} lastForwarded=${ago(_lastAudioSentAt)} '
        'lastTranscript=${ago(_lastTranscriptAt)} frames=$_chunksSent '
        'pendingBuffer=${_pending.length} pcmPeak=$peakPct%';
  }
}
