// lib/chat/services/stt_remote.dart
//
// Realtime speech for Voice Mode and Flow Mode.
//
// The microphone streams to the provider/model selected by Fulcrum's
// realtime_voice_stt route. Deepgram and AssemblyAI remain migration fallbacks
// while catalog-backed routes roll out; each adapter uses a short-lived token
// minted by the server, so audio never touches our infrastructure.
//
// Everything here degrades to false/null rather than throwing. The caller
// keeps the on-device recognizer as the final fallback, so a failure means
// "use the other engine", not "voice mode is broken".
//
// Ordinary prompt dictation deliberately does NOT come through here: it runs
// on the device's native recognizer (see speech.dart, SpeechOwner.dictation)
// and spends no remote speech credits.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart' as permissions;

import 'stt_route.dart';
import 'voice_audio_session.dart';
import 'voice_health.dart';
import 'stt/models.dart';
import 'stt/pcm.dart';
import 'stt/transcripts.dart';

export 'stt/models.dart';

part 'stt/capture.dart';
part 'stt/sockets.dart';

part 'stt_remote/errors.dart';
part 'stt_remote/tokens.dart';
part 'stt_remote/startup.dart';
part 'stt_remote/reconnect.dart';
part 'stt_remote/settlement.dart';

/// Proxies may return JSON as text or HTML/plain-text errors on 5xx.
/// Decode only objects; never cast an infrastructure error body to a map.
Map<String, dynamic>? decodeSpeechTokenResponse(dynamic body) {
  if (body is Map<String, dynamic>) return body;
  if (body is String) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
    }
  }
  return null;
}

/// Keep decoding under our control even when a proxy labels HTML as JSON.
Future<Response<dynamic>> requestSpeechToken(
  Dio dio,
  String endpoint, {
  required String idToken,
  required Map<String, dynamic> data,
}) => dio.post<dynamic>(
  endpoint,
  data: data,
  options: Options(
    headers: {
      'Authorization': 'Bearer $idToken',
      'Content-Type': 'application/json; charset=UTF-8',
    },
    responseType: ResponseType.plain,
    validateStatus: (_) => true,
  ),
);

class _SpeechLease {
  const _SpeechLease({
    required this.token,
    required this.sessionId,
    required this.provider,
    this.allowanceVoiceSeconds,
    this.remainingVoiceSeconds,
    this.reservedVoiceSeconds,
    this.model,
    this.routeId,
  });

  final String token;
  final String? sessionId;
  final String provider;
  final int? allowanceVoiceSeconds;
  final int? remainingVoiceSeconds;
  final int? reservedVoiceSeconds;
  final String? model;
  final String? routeId;
}

class RemoteSttService {
  RemoteSttService._();
  static final RemoteSttService instance = RemoteSttService._();

  static const String _tokenEndpoint =
      "https://getspeechtoken-o5h7dmtija-ew.a.run.app";
  static const String _assemblyTokenEndpoint =
      "https://getassemblytoken-o5h7dmtija-ew.a.run.app";
  static const String _routeEndpoint =
      "https://getrealtimesttroute-o5h7dmtija-ew.a.run.app";
  static const String _settleUsageEndpoint =
      "https://settlespeechusage-o5h7dmtija-ew.a.run.app";

  // Raw PCM at 16 kHz mono: what Deepgram expects for linear16, and small
  // enough to stream comfortably on mobile data.
  static const int _sampleRate = 16000;

  /// `language=multi` selects nova-3 multilingual. Turkish is not covered by
  /// the cheaper monolingual model, so this is not an optional upgrade.
  final Dio _dio = createFulcrumHttp(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  /// How long to wait for the first buffer before deciding a microphone is
  /// not going to produce one. Android normally delivers within a couple of
  /// hundred milliseconds, and nothing waits on the full window when it does.
  static const Duration _audioProbe = Duration(milliseconds: 1500);

  /// Speech captured while the socket is still being opened, so the opening
  /// words are not lost. Bounded: a socket that never arrives must not grow
  /// this without limit. 200 buffers of 16 kHz mono is a few seconds.
  static const int _maxPendingChunks = 200;

  AudioRecorder? _recorder;
  WebSocket? _socket;
  StreamSubscription<Uint8List>? _micSubscription;
  final List<Uint8List> _pending = [];
  Completer<void>? _firstChunk;
  bool _closing = false;

  /// The callbacks of the ACTIVE capture, stored so a socket-only
  /// reconnect (see [reconnectSocket]) can reattach the same session's
  /// result/close/lease plumbing without re-opening the microphone.
  void Function(SttResult result)? _activeOnResult;
  void Function(SttCloseInfo info)? _activeOnClosed;
  void Function(SttLease lease)? _activeOnLease;
  String? _activeMode;
  VoiceLanguageState _languageState = const VoiceLanguageState();
  SttRoute? _stickyRoute;
  final Set<String> _failedRouteProviders = <String>{};

  /// When the last audio chunk actually reached the provider socket.
  /// KeepAlive is only sent while this is stale — never while audio frames
  /// are flowing (Deepgram's documented cadence is one `KeepAlive` every
  /// 3–5 seconds during expected gaps in audio).
  DateTime? _lastAudioSentAt;
  Timer? _keepAliveTimer;

  /// ── Capture-path health (real-device regression guard) ──
  ///
  /// A device log showed a session that claimed to be listening while the
  /// recorder had been silently paused by Android audio-focus churn: the
  /// socket stayed alive, KeepAlive frames flowed, and the only symptom was
  /// that no transcript ever arrived again. These counters make the capture
  /// path itself observable — a frame that is received from the microphone,
  /// a frame that is forwarded to the socket, and a transcript coming back
  /// are three different facts — and [_captureWatchdog] restarts the
  /// recorder when the first one stalls. See [captureStalled].

  /// When the last PCM frame was RECEIVED from the recorder, whether or not
  /// a socket was open to forward it to. Distinct from [_lastAudioSentAt]:
  /// a socket gap must not be misread as a microphone gap (and vice versa).
  DateTime? _lastMicFrameAt;

  /// When the current recorder last proved itself by delivering its first
  /// frame. Null until the capture opens.
  DateTime? _micOpenedAt;

  /// When the last transcript (interim or final) arrived from the provider.
  DateTime? _lastTranscriptAt;

  /// The last state the recorder reported (RECORD/PAUSE/STOP), for the
  /// health line — a capture that paused without stopping is exactly the
  /// failure the watchdog exists for.
  String? _recorderState;

  StreamSubscription? _recorderStateSub;
  Timer? _captureWatchdog;
  bool _recoveringCapture = false;

  /// A healthy recorder delivers frames continuously — silence is still
  /// bytes — so a gap this long means the capture path itself is dead
  /// (observed live: audio-focus churn paused the recorder mid-session).
  static const Duration captureStallThreshold = Duration(seconds: 2);

  /// How often the watchdog samples the capture path. Much shorter than
  /// [captureStallThreshold] so recovery begins within a second of the
  /// stall becoming visible.
  static const Duration _watchdogTick = Duration(milliseconds: 500);

  /// Pure stall decision for the capture watchdog, clock-injected for
  /// tests: has the microphone failed to deliver a frame for longer than
  /// [threshold]?
  ///
  /// Before the first frame ever arrives the clock runs from [micOpenedAt]
  /// instead, so the watchdog does not race the ordinary start probe; a
  /// null [micOpenedAt] means nothing is open yet, which is not a stall.
  @visibleForTesting
  static bool captureStalled({
    required DateTime? lastMicFrameAt,
    required DateTime? micOpenedAt,
    required DateTime now,
    Duration threshold = captureStallThreshold,
  }) {
    final reference = lastMicFrameAt ?? micOpenedAt;
    return reference != null && now.difference(reference) >= threshold;
  }

  /// The `msg_code` of the last provider Error message (e.g. `NET-0002`),
  /// captured before the close frame: Deepgram surfaces the NET code in the
  /// error it sends just before closing; the close frame itself often does
  /// not repeat it.
  String? _lastErrorMsgCode;

  /// Session epoch, bumped on every lifecycle boundary. Listeners capture it
  /// when they are created; a callback that fires for a session that is no
  /// longer current is dropped instead of tearing down its successor — a
  /// stale WebSocket's late onDone used to stop() whatever session had
  /// replaced it.
  int _epoch = 0;
  InputDevice? _builtIn;
  bool _checkedInput = false;

  // Only enumerate hardware after an existing grant. No permission prompt,
  // audio session, recording, provider lease or network traffic on chat entry.
  Future<void> prepareInput() async {
    if (kIsWeb || !Platform.isAndroid || _checkedInput || _recorder != null) return;
    _checkedInput = true;
    try {
      if (!await permissions.Permission.microphone.isGranted || _recorder != null) return;
      final probe = AudioRecorder();
      try {
        final device = await _resolveInputDevice(probe);
        if (device?.type == InputDeviceType.builtIn) _builtIn = device;
      } finally {
        await probe.dispose();
      }
    } catch (_) {
      // Resolve normally at capture time.
    }
  }

  /// Socket generation, bumped every time a socket is intentionally retired
  /// or replaced. The epoch alone cannot make an INTENTIONALLY closed
  /// socket's handlers go inert: a window-boundary rotation closes a socket
  /// that is still OPEN — its onDone would otherwise classify our own
  /// deliberate close as an unexpected death and stack a second reconnect
  /// on top of the rotation. Handlers capture their socket's generation;
  /// events from a superseded socket are dropped.
  int _socketGen = 0;

  /// Serializes start/stop through one queue: a second rapid start waits for
  /// the first to settle instead of opening a second microphone on top of
  /// the first recorder (the ghost-microphone race), and stop can never
  /// interleave with an in-flight start.
  Future<void>? _gate;

  /// Everything a caller can do to the lifecycle goes through here.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final previous = _gate ?? Future<void>.value();
    final result = previous.then((_) => action());
    _gate = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  String? _provider;
  String? _sessionId;
  double? _providerDurationSeconds;
  double? _providerSessionDurationSeconds;
  String? _providerRequestId;
  DateTime? _sessionStartedAt;

  // Enough of the session to tell the difference between a microphone that
  // never produced anything, audio that Deepgram never answered, and a
  // transcript that arrived. A session the user simply ends leaves no other
  // trace, so "it did nothing" and "it worked" looked identical from here.
  int _chunksSent = 0;
  int _transcriptsSeen = 0;

  /// Whether PCM has been forwarded to the CURRENT socket yet. Startup
  /// telemetry separates "frames received from the recorder" (the mic probe)
  /// from "frames actually on the wire" — a socket gap between the two is
  /// the difference between a capture problem and a connect problem.
  bool _pcmForwarded = false;

  /// Peak absolute PCM sample (0..1) since the last [healthLine] read — a
  /// read-and-reset gauge. Vendor HAL logs (`AudioRecordImpl:
  /// [audioRecordData][mute]` on Xiaomi/HyperOS) report the platform record
  /// track's mute STATE, not whether the bytes we receive are silent; frames
  /// flowing prove the capture is alive, and this proves the audio itself
  /// has energy. ~0% while frames flow means genuinely silent PCM (a real
  /// platform mute); a noise floor of a few % or speech peaks means the
  /// vendor label is cosmetic.
  double _peakSinceHealth = 0.0;

  bool get isActive => _socket != null;

  /// Latest microphone loudness, 0..1, derived from the PCM the recorder hands
  /// us. The on-device recogniser reports this itself; here it has to be
  /// measured, otherwise the waveform in the UI would sit still.
  final ValueNotifier<double> soundLevel = ValueNotifier<double>(0.0);

  /// Why the last attempt fell back, carried to the server on the next token
  /// request.
  ///
  /// Everything in this file degrades to false rather than throwing, which is
  /// right for the user and useless for diagnosis: a failure is indistinguishable
  /// from the feature not existing, and the only trace is a `debugPrint` on a
  /// device we do not have. Piggy-backing the reason onto a call the client
  /// already makes puts it in the function logs instead, with no new endpoint
  /// and nothing extra on the happy path.
  String? _lastFailure;

  /// True when the most recent token request was refused because the user's
  /// daily realtime-voice allowance is exhausted (server 403
  /// voice_daily_limit). Reset at the start of every new session attempt.
  /// The caller uses this to explain the failure to the user instead of
  /// showing a generic dead microphone.
  bool dailyVoiceLimitReached = false;

  /// An account/auth refusal applies to every speech engine.
  bool fallbackBlocked = false;

  @visibleForTesting
  static bool blocksSpeechFallback(int? status) =>
      status == 401 || status == 402 || status == 403;

  /// Build number and hardware, attached to every report.
  ///
  /// Two testers on two builds produced logs that could not be told apart,
  /// and the microphone question is a hardware question — which phone, which
  /// Android — so guessing at it from the server was hopeless. Gathered once
  /// and cached; failures are rare and this must never be the reason one goes
  /// unreported.
  Map<String, dynamic>? _context;

  /// Updates the session language prior without forcing a provider reconnect.
  /// A new route is requested only on the next session/recovery boundary.
  void setLanguageState(VoiceLanguageState state) =>
      _tokensSetLanguageState(state);

  /// Whether a refused mint is specifically the daily-voice-allowance
  /// refusal the UI must explain distinctly from every other failure (401
  /// auth, 5xx outage, a non-JSON platform crash page). ONLY this exact
  /// pair — HTTP 403 plus the server's `voice_daily_limit` error code —
  /// may ever raise the limit flag: a plain outage with a coincidental 403
  /// must never look like a spent allowance, because both the AssemblyAI
  /// takeover and the user-facing limit sheet branch on it.
  @visibleForTesting
  static bool isDailyVoiceLimitRefusal(
    int? statusCode,
    Map<String, dynamic>? body,
  ) => _errorsIsDailyVoiceLimitRefusal(statusCode, body);

  /// The telemetry code for a refused mint. 401 and 403 are named, the whole
  /// 5xx family collapses into one code (a cold-start OOM page and a gateway
  /// timeout need the same response from us, and one code stays greppable in
  /// the piggybacked failure report).
  @visibleForTesting
  static String mintRefusalCode(String provider, int? statusCode) =>
      _errorsMintRefusalCode(provider, statusCode);

  /// One short, single-line preview of a refusal body for the piggybacked
  /// failure report: the JSON `error` string when the body parsed, otherwise
  /// the RAW body — a cold-start 500 is an HTML crash page, not JSON, and
  /// that page is the diagnosis. Whitespace-collapsed and length-bounded so
  /// a crash page can never bloat the report (or crash anything on the way
  /// through — nothing here casts or parses the body).
  @visibleForTesting
  static String refusalBodyPreview(dynamic rawBody, [int limit = 160]) =>
      _errorsRefusalBodyPreview(rawBody, limit);

  /// Opens the microphone and starts transcribing.
  ///
  /// Returns false if the remote path could not be established, in which case
  /// nothing has been started and the caller should use the on-device engine.
  ///
  /// The microphone is opened and proven to be producing audio *before* a
  /// token is asked for. That ordering matters twice over. A grant costs the
  /// user credits, and a device whose microphone yields nothing was being
  /// charged for a session that could never transcribe a word. It also fixes
  /// the diagnosis: Deepgram closes an idle socket with a generic timeout, so
  /// a silent microphone used to surface as a network-looking error several
  /// steps away from the actual fault.
  Future<bool> start({
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    String? mode,
  }) => _startupStart(
    onResult: onResult,
    onClosed: onClosed,
    onLease: onLease,
    mode: mode,
  );

  /// True when the current session's microphone capture is still alive
  /// (recorder + subscription present): a socket that died on top of a live
  /// microphone can be reconnected without touching the capture.
  bool get isMicLive => _recorder != null && _micSubscription != null;

  /// Deepgram closes a stream that receives neither audio nor a
  /// `KeepAlive` within a 10-second window. The documented cadence is one
  /// `{"type": "KeepAlive"}` text frame every 3–5 seconds — sent ONLY while
  /// no audio is flowing (sending it during active streaming wastes the
  /// slot), so the tick fires only after the last chunk has aged past the
  /// interval.
  static const Duration keepAliveInterval = Duration(seconds: 4);

  /// Whether a keep-alive frame is due for [provider] at [now], given the
  /// time the last audio chunk actually reached the socket. Pure and
  /// clock-injected for tests.
  @visibleForTesting
  static bool keepAliveDue({
    required String? provider,
    required DateTime? lastAudioSentAt,
    required DateTime now,
    Duration interval = keepAliveInterval,
  }) => _errorsKeepAliveDue(
    provider: provider,
    lastAudioSentAt: lastAudioSentAt,
    now: now,
    interval: interval,
  );

  /// One line of runtime capture health. The voice session prints this
  /// periodically, which makes it impossible to claim "listening" while no
  /// audio frames are actually flowing: frame/forward/transcript ages are
  /// reported independently.
  String healthLine() => _errorsHealthLine();

  /// Reconnects ONLY the provider socket of the current session, keeping
  /// the microphone capture (recorder + subscription) exactly as it is.
  /// Chunks keep buffering in [_pending] while the socket is down and are
  /// flushed to the new socket by the first live frame.
  ///
  /// Returns true when a socket is open again (including when the current
  /// one turned out to be alive already). Returns false when there is no
  /// live capture to reconnect on top of, or when neither provider can mint
  /// a fresh token — the caller then falls back to a full engine restart,
  /// which also settles whatever is left.
  Future<bool> reconnectSocket() => _exclusive(_reconnectSocketInternal);

  /// Rotates the provider socket at the reserved-window boundary: the
  /// outgoing socket is settled, closed and replaced by a freshly minted
  /// one — WITHOUT touching the microphone capture. The recorder keeps
  /// streaming through the rotation, chunks buffer in [_pending] while no
  /// socket is open, and the first live frame flushes them to the new
  /// socket, so a rotation costs a provider token, never the user's words.
  ///
  /// Different from [reconnectSocket] (which runs after a socket died on
  /// its own): rotation deliberately closes a STILL-OPEN socket, so its
  /// close/done events must not be classified as an unexpected death and
  /// stack a second reconnect — [_socketGen] retires the outgoing handlers
  /// BEFORE the close.
  ///
  /// Returns true when a new socket is open and its lease announced.
  /// Returns false when rotation failed (no live capture, mint refused,
  /// connect failed) — the caller decides between a full engine restart
  /// and ending the session.
  Future<bool> rotateSocket() => _reconnectRotateSocket();

  /// Closes the microphone and the socket, asking Deepgram to flush whatever
  /// it is still holding so the last words are not lost.
  Future<void> stop() {
    // Serialized with start: a stop issued while a start is still connecting
    // waits its turn and then tears the session down, and repeated stops are
    // safe by construction.
    return _exclusive(_stopInternal);
  }

  /// Deepgram wraps transcripts in a Results envelope; anything else on the
  /// socket (metadata, keep-alives) is not a transcript.
  @visibleForTesting
  static SttResult? parseDeepgramTranscript(
    String raw, {
    void Function(String? msgCode, Object? detail)? onProviderError,
  }) => SpeechTranscripts.parseDeepgramTranscript(
    raw,
    onProviderError: onProviderError,
  );

  @visibleForTesting
  static SttResult? parseAssemblyTranscript(String raw) =>
      SpeechTranscripts.parseAssemblyTranscript(raw);

  // The socket stays open across turns. With manual commits the last
  // word would remain interim until the recorder closes.
  @visibleForTesting
  static const elevenTurnSettings = {
    'commit_strategy': 'vad',
    'vad_silence_threshold_secs': '0.8',
  };

  @visibleForTesting
  static SttResult? parseElevenLabsTranscript(String raw) =>
      SpeechTranscripts.parseElevenLabsTranscript(raw);
}
