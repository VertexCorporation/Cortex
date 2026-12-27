import 'package:cortex/settings/preferences.dart';
import 'dart:async';

import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/stt_remote.dart';
import 'package:cortex/chat/services/tts_remote.dart';
import 'package:cortex/chat/services/voice_audio_session.dart';
import 'package:cortex/chat/services/voice_barge_in.dart';
import 'package:cortex/chat/services/voice_echo.dart';
import 'package:cortex/chat/services/voice_background.dart';
import 'package:cortex/chat/services/voice_health.dart';
import 'package:cortex/chat/services/voice_sounds.dart';
import 'package:cortex/chat/services/voice_turns.dart';
import 'package:cortex/chat/services/flow.dart';

import 'flow_text.dart';
import 'voice/connection_policy.dart';
import 'voice/speech_queue.dart';
import 'voice/speech_text.dart';

part 'voice/playback.dart';

part 'voice/lifecycle.dart';
part 'voice/flow.dart';
part 'voice/turns.dart';
part 'voice/recognition.dart';

/// The realtime Voice/Flow lifecycle. One enum, one truth: no combination of
/// booleans can put the session in two states at once. UI-compat: the four
/// original values keep their existing meaning for every consumer;
/// `connecting` (engine/session setup) and `failed` (the engine could not
/// start — the center button shows the mic so the user can retry) are new.
enum VoiceState { idle, connecting, listening, processing, speaking, failed }

/// Why the current (or most recent) session ended. Observability + near-limit
/// UX: the overlay can explain "limit reached" instead of just going dark.
enum VoiceEndReason { user, error, limit, inactivity, background }

class VoiceService extends ChangeNotifier with WidgetsBindingObserver {
  final SpeechService _speechService;
  final FlutterTts _flutterTts;
  late final Future<bool> _nativeTtsReady = _initTts();
  Future<void>? _sessionTeardown;
  int? _startingCapture;
  int? _foregroundGeneration;
  VoiceState _state = VoiceState.idle;
  bool _listeningCuePlayed = false;

  VoiceState get state => _state;

  // TEST MODE: Simulate flow without hardware mic
  bool get isTestMode => false; // FORCE DISABLED for production/testing
  Timer? _testModeTimer;

  String _currentLocale = "en-US";
  Timer? _silenceTimer;
  Timer? _providerEndTurnTimer;
  bool _providerEndTurnPending = false;
  Timer? _adaptiveSegmentTimer;
  Timer? _voiceTimer;
  Function(String)? _onFinalSentence; // Callback to send text to AI

  /// Prints the remote capture health line every few seconds while a
  /// session is live — last mic frame, last forwarded chunk, last
  /// transcript, socket state — so a stalled capture is visible in the
  /// device log instead of masquerading as "listening" (it once did: audio
  /// focus paused the recorder mid-session with zero other symptoms).
  Timer? _healthTimer;
  DateTime? _lastPlaybackEndedAt;
  int _sentenceSequence = 0;

  /// Turn-scoped telemetry flags: the first streamed AI chunk of a turn and
  /// the first transcript after playback both produce one [VoiceTelemetry]
  /// mark each, which is exactly the pair of timings real-device testing
  /// cares about (STT final → first AI token; TTS complete → next user
  /// audio).
  bool _flowTurnCompleted = false;
  int _consecutiveFlowFailures = 0;
  bool _firstAiChunkSeen = false;
  bool _discardInterruptedReply = false;
  bool get _canBargeIn =>
      !_discardInterruptedReply &&
      (_state == VoiceState.speaking ||
          (_state == VoiceState.processing && _firstAiChunkSeen));
  bool _firstSentenceSeen = false;
  bool _awaitingPostTtsTranscript = false;

  bool isFlowMode = false; // "Setup" mode (Flow selected but not started)
  bool isFlowActive = false; // "Active" mode (Flow loop running)
  int currentFlowAgentIndex = 0; // Blue, Red, Green, Yellow
  final FlowOrchestrator _flow = FlowOrchestrator();
  List<String> _flowModelIds = const [
    'cortex/auto',
    'cortex/auto',
    'cortex/auto',
    'cortex/auto',
  ];
  List<String?> _flowVoiceIds = const [null, null, null, null];
  FutureOr<void> Function(FlowParticipant participant, String modelId)?
  _onFlowTurn;
  VoidCallback? _onAssistantInterrupted;

  FlowPhase get flowPhase => _flow.phase;

  FlowParticipant get currentFlowParticipant =>
      FlowParticipant.values[currentFlowAgentIndex.clamp(0, 3)];

  List<String> get flowModelIds => List.unmodifiable(_flowModelIds);

  void configureFlow({
    required FutureOr<void> Function(
      FlowParticipant participant,
      String modelId,
    )
    onFlowTurn,
    required List<String> modelIds,
    List<String?>? voiceIds,
    VoidCallback? onAssistantInterrupted,
  }) {
    _onFlowTurn = onFlowTurn;
    _onAssistantInterrupted = onAssistantInterrupted;
    if (modelIds.length == FlowParticipant.values.length) {
      _flowModelIds = List.unmodifiable(modelIds);
    }
    if (voiceIds != null && voiceIds.length == FlowParticipant.values.length) {
      _flowVoiceIds = List.unmodifiable(voiceIds);
    }
  }

  // --- SESSION IDENTITY ---------------------------------------------------
  // Every async artifact of a voice session (STT results, silence timers,
  // TTS completions, flow turn timers, reconnect attempts) captures the
  // generation it belongs to; `_activeGeneration` is the only source of
  // "this session is alive". A callback whose generation is no longer active
  // is dropped — stale artifacts from a stopped session can never mutate its
  // successor. This is what makes start/stop idempotent under rapid taps.
  int _generation = 0;
  int? _activeGeneration;

  /// Null when no session is active.
  bool get isSessionActive => _activeGeneration != null;

  /// Why the last session ended (observability + UI messaging).
  VoiceEndReason? lastEndReason;

  // --- SESSION TIMEOUTS ---------------------------------------------------
  /// Inactivity timeout: a session that produces nothing (no speech, no
  /// assistant audio) for this long is an abandoned session — end it rather
  /// than letting it consume provider time and daily allowance forever.
  static const Duration _inactivityTimeout = Duration(seconds: 90);

  /// Fallback endpoint delay when the recognizer does not expose a turn-end
  /// signal. Short enough to feel conversational while tolerating a natural
  /// pause between clauses.
  static const Duration _voiceTurnSilence = Duration(milliseconds: 2100);

  /// Remote transcription can pause for network/provider jitter; keep its
  /// fallback at the historical two-second window unless the provider sends
  /// a trusted explicit end-of-turn event.
  static const Duration _remoteVoiceTurnSilence = Duration(milliseconds: 2600);

  /// Gives the transcript callback paired with a provider endpoint event a
  /// moment to update the turn buffer before submitting it.
  static const Duration _providerEndTurnSettle = Duration(milliseconds: 2100);
  static const Duration _adaptiveSegmentPause = Duration(milliseconds: 120);
  Timer? _inactivityTimer;

  /// The realtime-speech window the server reserved for the CURRENT provider
  /// session (from the mint response). The session recycles the provider
  /// connection at the end of its window so the server re-checks the daily
  /// pool at each mint — the client keeps this duty, the SERVER stays
  /// authoritative (it simply refuses the next mint when the pool is empty).
  int? _voiceWindowSeconds;

  /// Seconds the current provider session may run before the client recycles
  /// it (observability + tests).
  int? get voiceWindowSeconds => _voiceWindowSeconds;
  Timer? _windowTimer;
  Timer? _budgetTicker;
  bool _recyclePending = false;

  // --- REALTIME VOICE ALLOWANCE (server-authoritative, client mirrors) ----
  /// Daily realtime allowance for the user's tier (published by the server in
  /// `creditLimits.voiceDailySeconds`); null when unpublished (very old
  /// documents) — the UI then hides the countdown and the server still
  /// enforces at mint time.
  int? voiceAllowanceSeconds;

  /// Seconds left in the daily pool as the server last reported it. Updated
  /// at every mint; ticked down locally between mints for the countdown.
  int? remainingVoiceSeconds;

  /// True when the last STT start failed specifically because the daily
  /// voice allowance was exhausted (server 403 voice_daily_limit).
  bool get voiceLimitReached =>
      lastEndReason == VoiceEndReason.limit ||
      _speechService.remoteVoiceLimitReached;

  /// Whether the current capture runs on a remote provider (Deepgram or
  /// AssemblyAI) — the orb and the observability logs care.
  bool get sttEngineIsRemote => _speechService.isRemoteActive;

  // --- BARGE-IN (user interrupts assistant speech by talking) ------------
  /// Confidence-gated detector replacing the old "one transcript frame +
  /// three loud samples" heuristic: echo bleeds through that gate far too
  /// easily, and echo was solved at the cost of nothing being solved. The
  /// microphone stays OPEN while the assistant speaks (continuous capture,
  /// AEC untouched); the DETECTOR decides which evidence means the user
  /// started talking. See [BargeInDetector] for the exact gates.
  late final BargeInDetector _bargeIn = BargeInDetector(clock: _clock);

  // --- ECHO SUPPRESSION (transcript path) --------------------------------
  /// The same fingerprints the barge-in gate uses to reject echo, applied to
  /// the text that becomes the committed user turn: assistant speaker-bleed
  /// spans are stripped at ingest (see [AssistantEchoFilter]) while genuine
  /// user words before/after the span survive.
  late final AssistantEchoFilter _echoFilter = AssistantEchoFilter(
    clock: _clock,
  );

  // --- PER-TURN TRANSCRIPT LIFECYCLE --------------------------------------
  /// Session/turn identities and the CURRENT turn's buffer. The engine
  /// emissions are cumulative since the capture started (the capture
  /// deliberately outlives a turn); this tracker is what keeps every
  /// committed turn's words out of the next turn's outgoing message.
  late final VoiceTurnTracker _turns = VoiceTurnTracker(
    clock: _clock,
    echoFilter: _echoFilter,
  );

  /// The active user turn's transcript ('' when no live turn) — the live
  /// transcript card reads this.
  String get userTurnText => _turns.buffer;

  // --- RECONNECT ----------------------------------------------------------
  /// Provider sockets can die mid-session (idle closes, network drops). The
  /// session is still alive: reconnect up to this many times per session,
  /// then fall back and, if that fails too, end with [VoiceEndReason.error].
  static const int _maxReconnectsPerSession = 3;
  int _reconnectAttempts = 0;
  bool _reconnecting = false;

  /// Native-fallback auto-stop restarts (speech_to_text stops itself after
  /// silence): a bounded number of empty restarts before the session is
  /// given up as failed, so a broken recognizer cannot tight-loop.
  static const int _maxEmptyNativeRestarts = 3;
  int _emptyNativeRestarts = 0;

  // Live Transcript for UI Top Card
  String _liveTranscript = "";
  bool _isLiveUserMessage = true;

  String get liveTranscript => _liveTranscript;
  bool get isLiveUserMessage => _isLiveUserMessage;

  // Queue for TTS to speak text as it streams in from AI
  final _sentenceQueue = SpeechQueue();
  bool _isSpeaking = false;

  final RemoteTtsService _remoteTts = RemoteTtsService.instance;
  final VoiceBackgroundService _backgroundService = VoiceBackgroundService();

  /// Bumped whenever speech is cancelled. Remote audio is fetched over the
  /// network, so a sentence can still be in flight when the user interrupts;
  /// without this the reply they cut off would play a moment later.
  int _speechGeneration = 0;

  /// Abandons anything queued or in flight. Callers that clear the queue must
  /// go through here, otherwise an already-dispatched request still speaks.
  void _cancelPendingSpeech() {
    _speechGeneration++;
    _sentenceQueue.clear();
    _adaptiveSegmentTimer?.cancel();
    _adaptiveSegmentTimer = null;
    // Playback is over from the barge-in detector's point of view too: the
    // post-TTS echo discard window starts here. The transcript echo filter
    // opens its strong window from the same instant.
    _bargeIn.onAssistantSpeechStopped();
    _echoFilter.onAssistantSpeechStopped();
  }

  final StringBuffer _incomingTextBuffer = StringBuffer();
  final StringBuffer _fullAiResponseBuffer =
      StringBuffer(); // Accumulates full response for Flow Loop

  // Need to know when to switch back to listening
  bool _aiGenerationComplete = false;

  VoiceService({
    required this._speechService,
    FlutterTts? flutterTts,
    DateTime Function()? clock,
    Duration Function(SttCloseInfo info, int attempt)? reconnectBackoff,
  }) : _clock = clock ?? DateTime.now,
       _reconnectBackoffOverride = reconnectBackoff,
       _flutterTts = flutterTts ?? FlutterTts() {
    _backgroundService.onStopRequested = () {
      unawaited(stopSession(reason: VoiceEndReason.user));
    };
    _speechService.addListener(_onSpeechStatusChange);
    // An active Voice session opts into the platform's audio lifetime before
    // the activity can be backgrounded. The native service owns only the
    // notification/process lifetime; Flutter remains the sole recorder,
    // socket and playback owner.
    WidgetsBinding.instance.addObserver(this);
  }

  /// Time source, injectable so tests can drive the barge-in windows
  /// deterministically instead of sleeping real milliseconds.
  final DateTime Function() _clock;

  /// Reconnect backoff policy, injectable for tests (the default is the
  /// classification-driven jittered policy in [_reconnectDelayFor]).
  final Duration Function(SttCloseInfo info, int attempt)?
  _reconnectBackoffOverride;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final gen = _activeGeneration;
    if (gen != null &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached)) {
      debugPrint(
        '[VoiceService] Session $gen remains active while app is $state.',
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _speechService.removeListener(_onSpeechStatusChange);
    _cancelAllTimers();
    _activeGeneration = null;
    _backgroundService.onStopRequested = null;
    _cancelPendingSpeech();
    unawaited(_releaseSessionAudio());
    super.dispose();
  }

  void toggleFlowMode() => _flowToggleFlowMode();

  void setFlowMode(bool enabled) => _flowSetFlowMode(enabled);

  void startFlow() => _flowStartFlow();

  // Overload startFlow to accept the prompt text directly from UI
  void startFlowWithPrompt(String prompt) => _flowStartFlowWithPrompt(prompt);

  bool _isFlowInterrupted = false;

  void interruptFlowAndListen() => _flowInterruptFlowAndListen();

  void stopSpeaking({BuildContext? context}) =>
      _flowStopSpeaking(context: context);

  bool _shouldNextMessageBeHidden = false;

  bool get shouldNextMessageBeHidden {
    final val = _shouldNextMessageBeHidden;
    _shouldNextMessageBeHidden = false; // consume it
    return val;
  }

  void _updateVoiceParams(int index) async {
    // 0: Normal
    // 1: Deeper/Slower
    // 2: Higher/Faster
    // Also use Language
    await _flutterTts.setLanguage(_currentLocale);

    switch (index) {
      case 0:
        await _flutterTts.setPitch(1.0);
        await _flutterTts.setSpeechRate(0.5 * Preferences.instance.rate); // Default is usually 0.5
        break;
      case 1:
        await _flutterTts.setPitch(0.65);
        await _flutterTts.setSpeechRate(0.45 * Preferences.instance.rate);
        break;
      case 2:
        await _flutterTts.setPitch(1.3);
        await _flutterTts.setSpeechRate(0.55 * Preferences.instance.rate);
        break;
      default:
        await _flutterTts.setPitch(1.0);
    }
  }

  // --- Main Control Methods ---------------------------------------------------

  /// Starts a Voice/Flow session. IDEMPOTENT: while a session is active this
  /// is a no-op — rapid repeated presses of the Voice button can never create
  /// a second microphone, a second STT connection, or a second callback set.
  Future<void> startSession({
    DateTime? tappedAt,
    BuildContext? context,
    required String locale,
    required Function(String) onFinalSentence,
    String? systemPrompt,
    String? greeting,
  }) => _lifecycleStartSession(
    tappedAt: tappedAt,
    context: context,
    locale: locale,
    onFinalSentence: onFinalSentence,
    systemPrompt: systemPrompt,
    greeting: greeting,
  );

  /// Ends the session. IDEMPOTENT: safe to call any number of times — with no
  /// active session it still sweeps everything (cheap, and it guarantees no
  /// microphone, socket, player or timer can ever survive a closed overlay).
  ///
  /// Order matters: `_activeGeneration` is cleared FIRST, so every in-flight
  /// artifact of the session (STT results, silence/finalize timers, TTS
  /// completions, flow turns, reconnects) is already dead by the time the
  /// microphone and audio players are torn down.
  Future<void> stopSession({
    bool resetState = true,
    VoiceEndReason reason = VoiceEndReason.user,
  }) => _lifecycleStopSession(resetState: resetState, reason: reason);

  // --- STT Logic -------------------------------------------------------------

  /// (Re)opens the microphone for the current session — also the UI's
  /// "restart from idle" entry point: when no session is active it creates a
  /// fresh session generation (the stored send-callback and locale are
  /// reused), so rapid repeated presses simply reuse the same idempotent path.
  void startListening({BuildContext? context}) =>
      _turnsStartListening(context: context);

  /// True when the CURRENT user turn has recognisable text. Turn-scoped by
  /// definition: a committed turn's words never count here again.
  bool get hasRecognizedText => _turnsHasRecognizedText;

  void manualSubmit(BuildContext context) => _turnsManualSubmit(context);

  BuildContext? _lastContext;

  /// Called by SendService when AI streams text chunks.
  void onAiStreamCallback(String chunk) => _turnsOnAiStreamCallback(chunk);

  /// Called when AI response is completely finished.
  void onAiResponseFinished() => _turnsOnAiResponseFinished();

  void setAiGenerationComplete(bool complete) =>
      _turnsSetAiGenerationComplete(complete);

  /// Jittered backoff for a reconnect attempt, driven by the close
  /// classification. Pure and exposed for tests.
  ///
  ///  * reconnectImmediate (Deepgram NET-0001, the client went silent):
  ///    retry fast and keep the line warm — the microphone is supposedly
  ///    streaming, so this is a blip, and the socket-only reconnect makes
  ///    the gap a few hundred milliseconds.
  ///  * reconnect (NET-0000 / unknown abnormal close): exponential from
  ///    0.5s, capped at 3s so a user never waits longer than that for a
  ///    provider hiccup.
  ///  * reconnectExtended (NET-0002 no-audio idle timeout): the
  ///    connection was idle long enough to time out — take the retry slower
  ///    and let the keep-alive supervision own the steady state.
  ///
  /// The jitter keeps a fleet of clients from thundering a provider blip
  /// in lockstep.
  @visibleForTesting
  static Duration reconnectDelayFor(SttCloseInfo info, int attempt) {
    final jitter = DateTime.now().microsecondsSinceEpoch % 250;
    return speechReconnectDelay(info.closeClass, attempt, jitter: jitter);
  }

  Duration _backoffFor(SttCloseInfo info, int attempt) {
    final override = _reconnectBackoffOverride;
    if (override != null) return override(info, attempt);
    return reconnectDelayFor(info, attempt);
  }

  /// Seconds after a lease lands at which the window-boundary rotation may
  /// fire. Long windows rotate 10 s BEFORE the reservation expires so the
  /// re-mint lands in time; SHORT windows — the daily pool's final seconds —
  /// run their full length instead. The old `window - 10` went NEGATIVE for
  /// any window <= 10 s (window=3 scheduled a recycle at -7 s) and fired the
  /// recycle the instant the lease arrived, tearing the session down before
  /// the user's first word — the immediate-recycle failure seen on device.
  @visibleForTesting
  static int windowRecycleDelaySeconds(int window) =>
      speechRecycleDelaySeconds(window);


  void _publishChanges() => notifyListeners();
}
