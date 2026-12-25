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

import 'stt_route.dart';
import 'voice_audio_session.dart';
import 'voice_health.dart';
import 'stt/models.dart';
import 'stt/pcm.dart';
import 'stt/transcripts.dart';

export 'stt/models.dart';

part 'stt/capture.dart';
part 'stt/sockets.dart';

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

  Future<Map<String, dynamic>> _deviceContext() async {
    final cached = _context;
    if (cached != null) return cached;

    final gathered = <String, dynamic>{};
    try {
      gathered["build"] = (await PackageInfo.fromPlatform()).buildNumber;
    } catch (_) {}
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await plugin.androidInfo;
        gathered["device"] = "${a.manufacturer} ${a.model}";
        gathered["os"] =
            "Android ${a.version.release} (SDK ${a.version.sdkInt})";
      } else if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        gathered["device"] = i.utsname.machine;
        gathered["os"] = "iOS ${i.systemVersion}";
      }
    } catch (_) {}

    _context = gathered;
    return gathered;
  }

  // Failure codes can be sent to the server. Never include response or socket details.
  void _fail(String code, [Object? detail]) {
    _lastFailure = code;
    debugPrint("[RemoteStt] $_lastFailure");
  }

  /// Sends the last failure on its own, buying nothing.
  ///
  /// Used when the session ends before a token is needed. The server
  /// recognises `reportOnly` and logs without charging, so diagnosing a broken
  /// microphone never costs the user credits.
  Future<void> _report() async {
    final failure = _lastFailure;
    if (failure == null) return;
    _lastFailure = null;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final idToken = await user.getIdToken();
      if (idToken == null) return;

      await _dio.post<dynamic>(
        _tokenEndpoint,
        data: <String, dynamic>{
          'lastFailure': failure,
          'reportOnly': true,
          if (_stickyRoute?.provider != null)
            'provider': _stickyRoute!.provider,
          if (_stickyRoute?.model != null) 'model': _stickyRoute!.model,
          ...await _deviceContext(),
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } catch (e) {
      debugPrint("[RemoteStt] Could not report failure");
    }
  }

  /// Updates the session language prior without forcing a provider reconnect.
  /// A new route is requested only on the next session/recovery boundary.
  void setLanguageState(VoiceLanguageState state) {
    _languageState = state;
  }

  Future<SttRoute?> _fetchDynamicRoute({String? mode}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final idToken = await user.getIdToken();
      if (idToken == null) return null;
      final route = _stickyRoute;
      final response = await requestSpeechToken(
        _dio,
        _routeEndpoint,
        idToken: idToken,
        data: <String, dynamic>{
          'mode': ?mode,
          ..._languageState.toJson(),
          if (_failedRouteProviders.isNotEmpty)
            'excludeProviders': _failedRouteProviders.toList(growable: false),
          if (route != null) 'currentRoute': route.toRequestJson(),
        },
      );
      final data = decodeSttRouteBody(response.data);
      if (response.statusCode != 200) {
        dailyVoiceLimitReached = isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        fallbackBlocked = blocksSpeechFallback(response.statusCode);
        _fail(
          mintRefusalCode('stt_route', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} ${refusalBodyPreview(response.data)}',
        );
        return null;
      }
      final parsed = SttRoute.fromBody(data);
      if (parsed == null) {
        _fail('STT_ROUTE_MALFORMED', '200 without provider/model/token');
        return null;
      }
      _stickyRoute = parsed;
      VoiceTelemetry.mark(
        'STT route selected provider=${parsed.provider} model=${parsed.model} '
        'sticky=${data?['explain'] is Map && (data?['explain'] as Map)['reason'] == 'sticky_session_route'}',
      );
      return parsed;
    } catch (error) {
      _fail('STT_ROUTE_REQUEST_FAILED', error);
      return null;
    }
  }

  /// Asks the server for a short-lived Deepgram token. Returns null when
  /// dictation is unavailable — no session, no balance, provider down.
  Future<_SpeechLease?> _fetchToken({String? mode}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      VoiceTelemetry.mark('STT lease auth start');
      final idToken = await user.getIdToken();
      if (idToken == null) return null;

      final previousFailure = _lastFailure;
      _lastFailure = null;

      VoiceTelemetry.mark('STT lease request start');
      final response = await requestSpeechToken(
        _dio,
        _tokenEndpoint,
        idToken: idToken,
        data: <String, dynamic>{
          if (previousFailure != null) ...{
            'lastFailure': previousFailure,
            ...await _deviceContext(),
          },
          'mode': ?mode,
        },
      );

      fallbackBlocked = blocksSpeechFallback(response.statusCode);
      final data = decodeSpeechTokenResponse(response.data);
      if (response.statusCode != 200) {
        // Only the exact 403 + voice_daily_limit pair raises the limit flag
        // (see isDailyVoiceLimitRefusal): a plain outage must never look
        // like a spent allowance, because the takeover and the UI both
        // branch on it.
        dailyVoiceLimitReached = isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        // A non-JSON 5xx (a platform cold-start crash page) degrades to a
        // named failure code instead of a crash or a silent null; the code
        // and the body preview ride to the server with the next token
        // request, which is how an OOM at the endpoint becomes visible
        // without a device log.
        _fail(
          mintRefusalCode('deepgram', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} '
          '${refusalBodyPreview(response.data)}',
        );
        VoiceTelemetry.mark('STT lease refused (HTTP ${response.statusCode})');
        debugPrint("[RemoteStt] Token declined: HTTP ${response.statusCode}");
        return null;
      }
      final token = data?['token'];
      if (token is! String || token.isEmpty) {
        // HTTP 200 without a usable token is a server-side defect; without
        // saying so it is indistinguishable from a mint that never happened.
        _fail("DEEPGRAM_MINT_MALFORMED", "200 without a usable token");
        return null;
      }
      final sessionId = data?['sessionId'];
      final model = data?['model'];
      final voice = _readVoiceFields(data);
      final provider = data?['provider'] == 'assemblyai'
          ? 'assemblyai'
          : 'deepgram';
      VoiceTelemetry.mark('STT lease granted ($provider)');
      return _SpeechLease(
        token: token,
        sessionId: sessionId is String ? sessionId : null,
        provider: provider,
        model: model is String ? model : null,
        allowanceVoiceSeconds: voice?['allowanceSeconds'],
        remainingVoiceSeconds: voice?['remainingSeconds'],
        reservedVoiceSeconds: voice?['reservedSeconds'],
      );
    } catch (e) {
      _fail("DEEPGRAM_MINT_REQUEST_FAILED", e);
      debugPrint("[RemoteStt] Token request failed");
      return null;
    }
  }

  /// Parses the server's `voice` allowance block from a mint response.
  /// Null values everywhere when the server predates the allowance contract.
  static Map<String, int?>? _readVoiceFields(Map<String, dynamic>? data) {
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
  ) {
    return statusCode == 403 && body?['error'] == 'voice_daily_limit';
  }

  /// The telemetry code for a refused mint. 401 and 403 are named, the whole
  /// 5xx family collapses into one code (a cold-start OOM page and a gateway
  /// timeout need the same response from us, and one code stays greppable in
  /// the piggybacked failure report).
  @visibleForTesting
  static String mintRefusalCode(String provider, int? statusCode) {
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

  /// One short, single-line preview of a refusal body for the piggybacked
  /// failure report: the JSON `error` string when the body parsed, otherwise
  /// the RAW body — a cold-start 500 is an HTML crash page, not JSON, and
  /// that page is the diagnosis. Whitespace-collapsed and length-bounded so
  /// a crash page can never bloat the report (or crash anything on the way
  /// through — nothing here casts or parses the body).
  @visibleForTesting
  static String refusalBodyPreview(dynamic rawBody, [int limit = 160]) {
    final decoded = decodeSpeechTokenResponse(rawBody);
    if (decoded != null) {
      final error = decoded['error'];
      if (error is String) return _collapseForReport(error, limit);
      return 'unrecognized error object';
    }
    return _collapseForReport(rawBody?.toString() ?? '', limit);
  }

  static String _collapseForReport(String text, int limit) {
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

  Future<_SpeechLease?> _fetchAssemblyToken({String? mode}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final idToken = await user.getIdToken();
      if (idToken == null) return null;

      final response = await requestSpeechToken(
        _dio,
        _assemblyTokenEndpoint,
        idToken: idToken,
        data: mode == null
            ? const <String, dynamic>{}
            : <String, dynamic>{'mode': mode},
      );
      fallbackBlocked = blocksSpeechFallback(response.statusCode);
      final data = decodeSpeechTokenResponse(response.data);
      if (response.statusCode != 200) {
        // Same exact-pair rule as the Deepgram mint: only 403 +
        // voice_daily_limit means the pool is spent; a 401 or a non-JSON
        // 5xx crash page is an outage, never a spent allowance.
        dailyVoiceLimitReached = isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        _fail(
          mintRefusalCode('assemblyai', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} '
          '${refusalBodyPreview(response.data)}',
        );
        VoiceTelemetry.mark(
          'STT assembly lease refused (HTTP ${response.statusCode})',
        );
        return null;
      }
      final token = data?['token'];
      if (token is! String || token.isEmpty) {
        _fail("ASSEMBLY_MINT_MALFORMED", "200 without a usable token");
        return null;
      }
      final sessionId = data?['sessionId'];
      final model = data?['model'];
      final voice = _readVoiceFields(data);
      VoiceTelemetry.mark('STT assembly lease granted');
      return _SpeechLease(
        token: token,
        sessionId: sessionId is String ? sessionId : null,
        provider: 'assemblyai',
        model: model is String ? model : null,
        allowanceVoiceSeconds: voice?['allowanceSeconds'],
        remainingVoiceSeconds: voice?['remainingSeconds'],
        reservedVoiceSeconds: voice?['reservedSeconds'],
      );
    } catch (e) {
      _fail("ASSEMBLY_MINT_REQUEST_FAILED", e);
      debugPrint("[RemoteStt] AssemblyAI token request failed");
      return null;
    }
  }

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
  }) {
    // Serialized with every other lifecycle operation: rapid repeated calls
    // can never open a second microphone or socket on top of the first — the
    // race that used to leave a ghost recorder streaming forever.
    return _exclusive(() async {
      try {
        return await _startInternal(
          onResult: onResult,
          onClosed: onClosed,
          onLease: onLease,
          mode: mode,
        );
      } catch (error) {
        _fail('START_FAILED', error);
        unawaited(_report());
        await _stopInternal();
        return false;
      }
    });
  }

  Future<bool> _openDynamicRoute(
    SttRoute route, {
    required AudioRecorder recorder,
    required int epoch,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
  }) async {
    final lease = _SpeechLease(
      token: route.token,
      sessionId: route.sessionId,
      provider: route.provider,
      model: route.model,
      routeId: route.routeId,
      allowanceVoiceSeconds: route.allowanceVoiceSeconds,
      remainingVoiceSeconds: route.remainingVoiceSeconds,
      reservedVoiceSeconds: route.reservedVoiceSeconds,
    );
    final opened = switch (route.provider) {
      'elevenlabs' => await _startElevenLabs(
        recorder: recorder,
        token: route.token,
        model: route.model,
        language: route.language,
        sessionId: route.sessionId,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
      'assemblyai' => await _startAssemblyAi(
        recorder: recorder,
        token: route.token,
        model: route.model,
        sessionId: route.sessionId,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
      _ => await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
    };
    if (opened) {
      _announceLease(lease, onLease);
      return true;
    }
    await _abandonLease(lease);
    return false;
  }

  Future<bool> _startInternal({
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    String? mode,
  }) async {
    final int epoch = ++_epoch;
    dailyVoiceLimitReached = false;
    fallbackBlocked = false;
    // Every transcript that reaches the caller also refreshes the health
    // clock — "last transcript received" is one of the facts the health line
    // reports, and the watchdog's recovery decisions are auditable from it.
    void stampedOnResult(SttResult result) {
      _lastTranscriptAt = DateTime.now();
      if (result.language != null && result.confidence != null) {
        _languageState = _languageState.observe(
          result.language,
          result.confidence!,
        );
      }
      onResult(result);
    }

    // The active capture's plumbing is stored for socket-only reconnects.
    _activeOnResult = stampedOnResult;
    _activeOnClosed = onClosed;
    _activeOnLease = onLease;
    _activeMode = mode;
    _lastErrorMsgCode = null;
    _lastAudioSentAt = null;
    _lastMicFrameAt = null;
    _micOpenedAt = null;
    _lastTranscriptAt = null;
    _recorderState = null;
    _recoveringCapture = false;
    _pcmForwarded = false;
    _peakSinceHealth = 0.0;
    // Defense in depth: a previous session that somehow survived is torn
    // down before anything new opens — exactly one recorder and one socket
    // may exist at any moment.
    if (_socket != null || _recorder != null || _micSubscription != null) {
      await _stopInternal();
      if (epoch != _epoch) return false;
    }
    _closing = false;
    _pending.clear();
    _failedRouteProviders.clear();

    final recorder = AudioRecorder();
    try {
      if (!await recorder.hasPermission()) {
        // Reported like any other failure. This one returns before a token is
        // ever needed, so without saying so explicitly a device that simply
        // never got microphone permission is invisible from the server —
        // indistinguishable from a tester who did not try.
        _fail("PERMISSION_DENIED");
        unawaited(_report());
        await recorder.dispose();
        return false;
      }
    } catch (e) {
      _fail("PERMISSION_CHECK_FAILED", e);
      unawaited(_report());
      await recorder.dispose();
      return false;
    }

    _recorder = recorder;

    // ── 1. A microphone that is actually recording ──
    if (!await _openMicrophone(recorder, epoch: epoch, onClosed: onClosed)) {
      // Nothing further will be requested, so this failure would never reach
      // the server on its own — and a microphone that never yields audio is
      // exactly the failure worth seeing. Reported explicitly, without buying
      // anything.
      unawaited(_report());
      await _stopInternal();
      return false;
    }

    // ── 2. Ask the role-based router for a sticky provider/model route. ──
    // The legacy provider endpoints remain the migration fallback while
    // deployments converge on the generic route function.
    final dynamicRoute = await _fetchDynamicRoute(mode: mode);
    if (dynamicRoute != null) {
      final opened = await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: epoch,
        onResult: stampedOnResult,
        onClosed: onClosed,
        onLease: onLease,
      );
      if (opened) {
        return true;
      }
      _failedRouteProviders.add(dynamicRoute.provider);
      final retryRoute = await _fetchDynamicRoute(mode: mode);
      if (retryRoute != null &&
          await _openDynamicRoute(
            retryRoute,
            recorder: recorder,
            epoch: epoch,
            onResult: stampedOnResult,
            onClosed: onClosed,
            onLease: onLease,
          )) {
        return true;
      }
      if (fallbackBlocked) {
        await _stopInternal();
        return false;
      }
    }

    // ── 3. Legacy migration fallback: buy a Deepgram token. ──
    final lease = await _fetchToken(mode: mode);
    if (lease == null) {
      if (fallbackBlocked) {
        await _stopInternal();
        return false;
      }
      // Deepgram is out of tokens; AssemblyAI takes over the same live
      // microphone before the session is torn down.
      final assemblyLease = await _fetchAssemblyToken(mode: mode);
      if (assemblyLease != null) {
        final startedAssembly = await _startAssemblyAi(
          recorder: recorder,
          token: assemblyLease.token,
          model: assemblyLease.model ?? 'universal-3-5-pro',
          sessionId: assemblyLease.sessionId,
          epoch: epoch,
          onResult: stampedOnResult,
          onClosed: onClosed,
        );
        if (startedAssembly) {
          _announceLease(assemblyLease, onLease);
          return true;
        }
        // The minted takeover lease died with the failed connect: settle it
        // now, or its reserved window strands against the daily pool for the
        // rest of the day.
        await _abandonLease(assemblyLease);
      }
      _fail("NO_TOKEN");
      await _stopInternal();
      return false;
    }

    // ── 3. The socket. Speech captured while it opens is buffered, so the
    //       first word survives the round trip. ──
    final opened = await _openDeepgramSocket(
      lease: lease,
      epoch: epoch,
      onResult: stampedOnResult,
      onClosed: onClosed,
    );
    if (opened) {
      _announceLease(lease, onLease);
      return true;
    }
    // Deepgram's door did not open. The dead lease is settled FIRST and the
    // settle is AWAITED: the takeover below mints from the same daily pool,
    // and a still-standing reservation makes that pool look exhausted to the
    // server — the reservation stack that burned a tester's entire daily
    // allowance without a single real session.
    await _abandonLease(lease);
    final assemblyLease = await _fetchAssemblyToken(mode: mode);
    if (assemblyLease != null) {
      final startedAssembly = await _startAssemblyAi(
        recorder: recorder,
        token: assemblyLease.token,
        model: assemblyLease.model ?? 'universal-3-5-pro',
        sessionId: assemblyLease.sessionId,
        epoch: epoch,
        onResult: stampedOnResult,
        onClosed: onClosed,
      );
      if (startedAssembly) {
        _announceLease(assemblyLease, onLease);
        return true;
      }
      await _abandonLease(assemblyLease);
    }
    await _stopInternal();
    return false;
  }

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
  }) {
    // Only Deepgram's documented keep-alive protocol is implemented here;
    // AssemblyAI's streaming protocol is different, and sending Deepgram's
    // frame to it would be an invented assumption.
    if (provider != 'deepgram') return false;
    if (lastAudioSentAt == null) return true;
    return now.difference(lastAudioSentAt) >= interval;
  }

  void _startKeepAlive(int epoch) {
    _stopKeepAlive();
    _keepAliveTimer = Timer.periodic(keepAliveInterval, (_) {
      if (epoch != _epoch) {
        _stopKeepAlive();
        return;
      }
      final socket = _socket;
      if (socket == null || socket.readyState != WebSocket.open) return;
      if (_provider == 'elevenlabs') return;
      if (!keepAliveDue(
        provider: _provider,
        lastAudioSentAt: _lastAudioSentAt,
        now: DateTime.now(),
      )) {
        return;
      }
      try {
        socket.add(jsonEncode({'type': 'KeepAlive'}));
        debugPrint(
          "[RemoteStt] KeepAlive sent (no audio for "
          "${keepAliveInterval.inSeconds}s).",
        );
      } catch (e) {
        debugPrint("[RemoteStt] KeepAlive failed");
      }
    });
  }

  void _stopKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
  }

  /// One line of runtime capture health. The voice session prints this
  /// periodically, which makes it impossible to claim "listening" while no
  /// audio frames are actually flowing: frame/forward/transcript ages are
  /// reported independently.
  String healthLine() {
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

  Future<bool> _reconnectSocketInternal() async {
    final onResult = _activeOnResult;
    final onClosed = _activeOnClosed;
    final onLease = _activeOnLease;
    if (onResult == null || !isMicLive) return false;

    // The socket is alive — nothing to do (a newer start may have landed
    // while this reconnect was queued behind it).
    final alive = _socket;
    if (alive != null && alive.readyState == WebSocket.open) return true;
    if (_closing) return false;

    // The dead socket's provider session still has to be settled before
    // the mint below replaces its identity, or its usage is never booked.
    final startedAt = _sessionStartedAt;
    await _settleUsage(
      provider: _provider,
      sessionId: _sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    final dead = _socket;
    _socket = null;
    try {
      await dead?.close();
    } catch (_) {}

    final epoch = _epoch;
    // Re-mint the sticky catalog route first. Only a failed route/provider
    // recovery falls through to the legacy provider walk.
    final dynamicRoute = await _fetchDynamicRoute(mode: _activeMode);
    final recorder = _recorder;
    if (dynamicRoute != null && recorder != null) {
      if (await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
        onLease: onLease,
      )) {
        return true;
      }
      if (fallbackBlocked) {
        return false;
      }
    }
    // A fresh legacy token — the old one died with the socket. Deepgram first,
    // then the AssemblyAI takeover, mirroring the migration fallback.
    final lease = await _fetchToken(mode: _activeMode);
    if (lease != null) {
      final opened = await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      );
      if (opened) {
        _announceLease(lease, onLease);
        return true;
      }
      // The re-minted lease died with the failed connect: settle it before
      // any further mint, or its reserved window strands against the pool.
      await _abandonLease(lease);
    }
    // When the daily pool is exhausted the takeover mint draws from the
    // same empty pool: a pointless request that would also report the limit
    // state as if it were new.
    if (!fallbackBlocked) {
      final assemblyLease = await _fetchAssemblyToken(mode: _activeMode);
      if (assemblyLease != null && recorder != null) {
        final started = await _startAssemblyAi(
          recorder: recorder,
          token: assemblyLease.token,
          model: assemblyLease.model ?? 'universal-3-5-pro',
          sessionId: assemblyLease.sessionId,
          epoch: epoch,
          onResult: onResult,
          onClosed: onClosed,
        );
        if (started) {
          _announceLease(assemblyLease, onLease);
          return true;
        }
        await _abandonLease(assemblyLease);
      }
    }

    // The socket could not be re-established; the caller falls back to a
    // full engine restart (which also settles the surviving capture).
    _fail("RECONNECT_FAILED", "socket-only reconnect could not mint/open");
    return false;
  }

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
  Future<bool> rotateSocket() => _exclusive(_rotateSocketInternal);

  Future<bool> _rotateSocketInternal() async {
    final onResult = _activeOnResult;
    final onClosed = _activeOnClosed;
    final onLease = _activeOnLease;
    if (onResult == null || !isMicLive) return false;
    if (_closing) return false;

    // Settle the outgoing socket's provider session BEFORE the mint below
    // replaces its identity, or its usage is never booked (mirrors the
    // reconnect path).
    final startedAt = _sessionStartedAt;
    await _settleUsage(
      provider: _provider,
      sessionId: _sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    // Retire the outgoing socket's handlers FIRST — otherwise its onDone
    // classifies this deliberate close as an unexpected death and fires a
    // second reconnect on top of the rotation.
    _socketGen++;
    final outgoing = _socket;
    _socket = null;
    try {
      await outgoing?.close();
    } catch (_) {}

    // A fresh sticky catalog route for the new socket. When the daily pool is exhausted
    // the mint is refused and the AssemblyAI takeover is pointless — its
    // mint draws from the same empty pool — so the rotation fails and the
    // caller ends the session with the limit reason.
    final dynamicRoute = await _fetchDynamicRoute(mode: _activeMode);
    final recorder = _recorder;
    if (dynamicRoute != null && recorder != null) {
      if (await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: _epoch,
        onResult: onResult,
        onClosed: onClosed,
        onLease: onLease,
      )) {
        VoiceTelemetry.mark('STT socket rotated (${dynamicRoute.provider})');
        return true;
      }
      if (fallbackBlocked) return false;
    }
    final lease = await _fetchToken(mode: _activeMode);
    if (lease != null) {
      final epoch = _epoch;
      final opened = await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      );
      if (opened) {
        _announceLease(lease, onLease);
        VoiceTelemetry.mark('STT socket rotated (deepgram)');
        return true;
      }
      // The rotation's fresh lease died with the failed connect: settle it
      // before the takeover mint reads the same daily pool.
      await _abandonLease(lease);
      if (!fallbackBlocked) {
        final assemblyLease = await _fetchAssemblyToken(mode: _activeMode);
        if (assemblyLease != null && recorder != null) {
          final started = await _startAssemblyAi(
            recorder: recorder,
            token: assemblyLease.token,
            model: assemblyLease.model ?? 'universal-3-5-pro',
            sessionId: assemblyLease.sessionId,
            epoch: epoch,
            onResult: onResult,
            onClosed: onClosed,
          );
          if (started) {
            _announceLease(assemblyLease, onLease);
            VoiceTelemetry.mark('STT socket rotated (assemblyai)');
            return true;
          }
          await _abandonLease(assemblyLease);
        }
      }
    }

    // No socket could replace the outgoing one; the caller falls back to a
    // full engine restart (which also settles the surviving capture).
    _fail("ROTATE_FAILED", "socket rotation could not mint/open");
    return false;
  }

  /// Publishes a mint response to the caller's lease callback.
  void _announceLease(
    _SpeechLease lease,
    void Function(SttLease lease)? onLease,
  ) {
    onLease?.call(
      SttLease(
        provider: lease.provider,
        sessionId: lease.sessionId,
        allowanceVoiceSeconds: lease.allowanceVoiceSeconds,
        remainingVoiceSeconds: lease.remainingVoiceSeconds,
        reservedVoiceSeconds: lease.reservedVoiceSeconds,
        model: lease.model,
        routeId: lease.routeId,
      ),
    );
  }

  /// Closes the microphone and the socket, asking Deepgram to flush whatever
  /// it is still holding so the last words are not lost.
  Future<void> stop() {
    // Serialized with start: a stop issued while a start is still connecting
    // waits its turn and then tears the session down, and repeated stops are
    // safe by construction.
    return _exclusive(_stopInternal);
  }

  Future<void> _stopInternal() async {
    // Invalidate every listener created by the session being stopped FIRST:
    // a late socket onDone or mic error arriving after this point must find
    // its epoch stale and do nothing.
    ++_epoch;

    // A session that captured audio and got nothing back is the case with no
    // other symptom: the socket behaved, the waveform moved, and the text
    // field stayed empty. Record it before the counters are cleared.
    if (_chunksSent > 0 && _transcriptsSeen == 0 && _socket != null) {
      _fail("NO_TRANSCRIPT", "chunks=$_chunksSent");
      // Sent now rather than waiting to ride along with the next token
      // request: a user who gets nothing back tends not to try again, and
      // that is exactly the session worth hearing about.
      unawaited(_report());
    }
    _chunksSent = 0;
    _transcriptsSeen = 0;

    _closing = true;
    soundLevel.value = 0.0;
    _pending.clear();
    _firstChunk = null;

    // The keep-alive clock, the capture watchdog and the reconnect plumbing
    // die with the capture they belonged to.
    _stopKeepAlive();
    _stopCaptureWatchdog();
    _lastAudioSentAt = null;
    _lastMicFrameAt = null;
    _micOpenedAt = null;
    _lastTranscriptAt = null;
    _recorderState = null;
    _recoveringCapture = false;
    _lastErrorMsgCode = null;
    _pcmForwarded = false;
    _peakSinceHealth = 0.0;
    _activeOnResult = null;
    _activeOnClosed = null;
    _activeOnLease = null;
    _activeMode = null;

    await _micSubscription?.cancel();
    _micSubscription = null;
    await _recorderStateSub?.cancel();
    _recorderStateSub = null;

    try {
      await _recorder?.stop();
    } catch (e) {
      debugPrint("[RemoteStt] Recorder stop failed");
    }
    try {
      await _recorder?.dispose();
    } catch (_) {}
    _recorder = null;

    final socket = _socket;
    final provider = _provider;
    final sessionId = _sessionId;
    final startedAt = _sessionStartedAt;
    _socket = null;
    if (socket != null) {
      try {
        if (socket.readyState == WebSocket.open) {
          if (provider == 'elevenlabs') {
            socket.add(
              jsonEncode({
                'message_type': 'input_audio_chunk',
                'audio_base_64': '',
                'commit': true,
              }),
            );
          } else {
            socket.add(
              jsonEncode({
                'type': provider == 'assemblyai' ? 'Terminate' : 'CloseStream',
              }),
            );
          }
          // Let the provider deliver its final usage metadata before closing.
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
        await socket.close();
      } catch (e) {
        debugPrint("[RemoteStt] Socket close failed");
      }
    }
    await _settleUsage(
      provider: provider,
      sessionId: sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _provider = null;
    _sessionId = null;
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;
    _sessionStartedAt = null;
  }

  /// Settles one usage session. Returns whether the server accepted the
  /// settlement — callers that must not lose a reservation (a minted lease
  /// whose socket never opened) retry on false; the ordinary end-of-session
  /// path treats a lost report as acceptable noise.
  Future<bool> _settleUsage({
    required String? provider,
    required String? sessionId,
    required double fallbackDurationSeconds,
  }) async {
    if (provider == null || sessionId == null) return false;
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = await user?.getIdToken();
      if (idToken == null) return false;
      final response = await _dio.post<void>(
        _settleUsageEndpoint,
        data: <String, dynamic>{
          'provider': provider,
          'sessionId': sessionId,
          if (_providerRequestId != null) 'requestId': _providerRequestId,
          'durationSeconds':
              _providerDurationSeconds ?? fallbackDurationSeconds,
          if (_providerSessionDurationSeconds != null)
            'sessionDurationSeconds': _providerSessionDurationSeconds,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[RemoteStt] Usage settlement failed');
      return false;
    }
  }

  /// Settles a minted lease whose socket never opened, releasing its
  /// reserved window (up to VOICE_WINDOW_SECONDS) back into the daily pool
  /// immediately. The settle is AWAITED on every path that is about to mint
  /// another lease from that same pool: a still-standing reservation makes
  /// the pool look exhausted to the server, so without this a failed connect
  /// stacked a fresh 300-second reservation onto the previous one and a few
  /// retries could burn the entire daily allowance with no real session ever
  /// having run (observed live: 720/720 seconds gone, every one stranded).
  ///
  /// A lease without a session id (a server predating the usage contract)
  /// reserved nothing, so there is nothing to release.
  Future<void> _abandonLease(_SpeechLease lease) async {
    final sessionId = lease.sessionId;
    if (sessionId == null) return;

    // An abandoned lease never produced provider usage: clear the trackers
    // so the settle books exactly zero (defense in depth — every caller
    // reaches here with them already null).
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    var settled = await _settleUsage(
      provider: lease.provider,
      sessionId: sessionId,
      fallbackDurationSeconds: 0,
    );
    if (!settled) {
      // One retry: whatever killed the connect often kills the first settle
      // too, and the reservation this must release is worth a second
      // attempt before it strands until the daily window rolls over.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      settled = await _settleUsage(
        provider: lease.provider,
        sessionId: sessionId,
        fallbackDurationSeconds: 0,
      );
    }
    VoiceTelemetry.mark(
      settled
          ? 'STT lease abandoned (${lease.provider}) — reservation released'
          : 'STT lease abandoned (${lease.provider}) — settlement failed',
    );
    if (!settled) {
      debugPrint(
        "[RemoteStt] Abandoned ${lease.provider} lease could not be "
        "settled; its reservation strands until the daily window rolls over",
      );
    }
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
