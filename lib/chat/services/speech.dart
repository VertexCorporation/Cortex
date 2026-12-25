import 'package:cortex/settings/preferences.dart';
import 'dart:async';

import 'package:cortex/performance/frame_coalescer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'stt_remote.dart';
import 'stt_route.dart';
import 'voice_turns.dart';

part 'speech/recognition.dart';

/// Who owns the microphone right now. There is exactly one logical owner at
/// any moment; a new owner always terminates the previous one's capture
/// before its own begins (see [SpeechService.startListening]).
enum SpeechOwner { dictation, voice, flow }

/// The one microphone gateway for the whole app.
///
/// Two deliberately separate speech experiences live behind this service:
///
///  * **Ordinary dictation** (`owner: SpeechOwner.dictation`) — the composer
///    microphone button. Runs on the device's NATIVE recognizer only: it
///    must stay effectively unlimited and inexpensive, and never spends
///    remote speech credits. The app language is mapped to the best
///    installed recognizer locale, with English as the fallback.
///
///  * **Voice Mode / Flow Mode** (`owner: SpeechOwner.voice` / `flow`) — the
///    realtime conversational surfaces. Remote-first ([RemoteSttService])
///    through Fulcrum's role-based realtime_voice_stt route, with the native
///    recognizer as the final resilience fallback.
class SpeechService with ChangeNotifier {
  final SpeechToText _speech = SpeechToText();
  final RemoteSttService _remote = RemoteSttService.instance;
  final FrameCoalescer _levelNotifications = FrameCoalescer();

  bool _usingRemote = false;
  bool _usingNative = false;
  bool _remoteLevelAttached = false;
  bool _disposed = false;
  String _finalizedText = "";
  bool _isDeviceSupported = true;
  bool _isListening = false;
  double _soundLevel = 0.0;
  Completer<bool>? _nativeStart;
  Future<void> _engineOperation = Future.value();
  static const _nativeListenTimeout = Duration(seconds: 5);

  /// The committed text of the previous VOICE user turn, in the exact raw
  /// cumulative form the engines emit (armed by [beginNewUserTurn]).
  ///
  /// Why this exists: the capture deliberately outlives a user turn (the
  /// continuous-session model), and BOTH engines emit text cumulative since
  /// the capture started — Deepgram/AssemblyAI append every utterance final
  /// to [_finalizedText], and the native plugin's `recognizedWords` covers
  /// its whole listen session. Without a boundary, turn 2's text arrives as
  /// "turn-1 words + turn-2 words" and the outgoing user message grows
  /// every turn.
  ///
  /// While armed, the committed span is stripped from the FRONT of every
  /// emission (normalized match — see
  /// [VoiceTurnTracker.stripCommittedPrefix]) and the accumulator is kept
  /// in sync, so a late final of the committed utterance can never leak
  /// into the next turn either. The guard disarms on the first fragment
  /// that does not extend the committed text (fresh speech).
  String _turnPrefix = "";

  /// The most recent RAW cumulative text handed to an onResult callback
  /// (pre-strip, pre-capitalization) — what [beginNewUserTurn] arms when
  /// the caller does not know the exact committed span.
  String _lastRawCumulative = "";

  /// Bumped on every stop: callbacks handed to a capture that has since been
  /// superseded are dropped instead of mutating the new session.
  int _generation = 0;

  /// Owner of the current capture (null while idle). Observability and the
  /// engine-status handlers both read this.
  SpeechOwner? _owner;

  /// Locale ids the native recognizer advertises (cached after the first
  /// native initialization). Null before the first probe.
  List<String>? _nativeLocaleIds;

  bool get isListening => _isListening;
  SpeechOwner? get currentOwner => _owner;

  /// Endpoint-only frames carry control information, never transcript text.
  /// Keep them out of the cumulative transcript accumulator.
  @visibleForTesting
  static bool shouldAccumulateRemoteTranscript(SttResult result) =>
      result.text.trim().isNotEmpty;

  /// True when the most recent remote mint was refused because the daily
  /// realtime-voice allowance is exhausted (server 403 voice_daily_limit).
  bool get remoteVoiceLimitReached => _remote.dailyVoiceLimitReached;

  /// Whether the CURRENT capture is running on a remote provider (vs native).
  bool get isRemoteActive => _usingRemote && _isListening;

  double get soundLevel =>
      _usingRemote ? _remote.soundLevel.value : _soundLevel;
  bool get isAvailable => _usingRemote || _speech.isAvailable;
  bool get isDeviceSupported => _isDeviceSupported;

  void _notifyNow() {
    if (_disposed) return;
    _levelNotifications.cancel();
    notifyListeners();
  }

  void _notifyVisualLevel() {
    if (_disposed) return;
    // Audio meters can emit substantially faster than the display. Keep the
    // newest value, but rebuild visual listeners at most once per frame.
    _levelNotifications.schedule(() {
      if (!_disposed) notifyListeners();
    });
  }

  void _attachRemoteLevel() {
    if (_remoteLevelAttached) return;
    _remote.soundLevel.addListener(_onRemoteLevel);
    _remoteLevelAttached = true;
  }

  void _detachRemoteLevel() {
    if (!_remoteLevelAttached) return;
    _remote.soundLevel.removeListener(_onRemoteLevel);
    _remoteLevelAttached = false;
  }

  Future<bool> _initializeDevice() async {
    return _speech.initialize(
      onStatus: (status) {
        if (!_usingNative || _disposed) return;
        final listening = status == SpeechToText.listeningStatus;
        if (!listening &&
            status != SpeechToText.notListeningStatus &&
            status != SpeechToText.doneStatus) {
          return;
        }
        final startup = _nativeStart;
        if (startup != null) {
          if (!startup.isCompleted) startup.complete(listening);
          return;
        }
        final changed = listening != _isListening;
        _isListening = listening;
        if (!listening) _soundLevel = 0.0;
        if (changed) _notifyNow();
      },
      onError: (e) {
        if (!_usingNative || _disposed) return;
        _isListening = false;
        _soundLevel = 0.0;
        if (e.errorMsg.contains('recognition service') ||
            e.errorMsg.contains('SpeechRecognizer')) {
          _isDeviceSupported = false;
        }
        debugPrint("Speech error: ${e.errorMsg}");
        final startup = _nativeStart;
        if (startup != null) {
          if (!startup.isCompleted) startup.complete(false);
          return;
        }
        _notifyNow();
      },
    );
  }

  Future<void> checkAvailability() async {
    if (_disposed) return;
    try {
      final available = await _exclusive(_initializeDevice);
      if (_disposed) return;
      if (available) _isDeviceSupported = true;
    } catch (e) {
      debugPrint("Speech Check Critical Failure");
      _isDeviceSupported = false;
    }
    _notifyNow();
  }

  /// Maps the app's language to the best native recognizer locale installed
  /// on this device, falling back to English when the language cannot be
  /// mapped. Requires the native engine to be initialized (call
  /// [_initializeDevice] first) so `locales()` can be probed.
  Future<String> _resolveNativeLocaleId(String languageCode) async {
    final code = languageCode.trim().toLowerCase();
    if (code.isEmpty) return 'en_US';
    if (_nativeLocaleIds == null) {
      try {
        final available = await _speech.locales();
        _nativeLocaleIds = available
            .map((locale) => locale.localeId)
            .toList(growable: false);
      } catch (_) {
        _nativeLocaleIds = const <String>[];
      }
    }
    final ids = _nativeLocaleIds ?? const <String>[];
    for (final id in ids) {
      final idLower = id.toLowerCase();
      if (idLower == code ||
          idLower.startsWith('$code-') ||
          idLower.startsWith('${code}_')) {
        return id;
      }
    }
    // The app language is not a supported recognition locale here: English
    // keeps dictation and the native fallback working.
    return 'en_US';
  }

  /// Starts a microphone capture under [owner], terminating any previous
  /// capture first — the microphone has exactly one logical owner.
  ///
  /// Engine policy belongs to the OWNER, not the caller's mood:
  ///  * dictation → native recognizer only, never remote, never a credit;
  ///  * voice/flow → remote first (catalog-selected provider), with the
  ///    native recognizer as the final resilience fallback.
  ///
  /// Returns whether a capture actually started. Every callback handed out is
  /// generation-guarded: results from a superseded capture never reach the
  /// session that replaced it.
  Future<bool> startListening({
    required String locale,
    required Function(String text) onResult,
    SpeechOwner owner = SpeechOwner.dictation,
    VoiceLanguageState? languageState,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    void Function(SttResult result)? onSttResult,
  }) {
    if (_disposed) return Future.value(false);
    final int generation = ++_generation;
    _cancelNativeStart();
    return _exclusive(() async {
      if (_disposed || generation != _generation) return false;
      try {
        return await _startListening(
          generation: generation,
          locale: owner == SpeechOwner.dictation && Pref.dictation.value != 0
              ? languageCodes[Pref.dictation.value] : locale,
          onResult: onResult,
          owner: owner,
          languageState: languageState,
          onClosed: onClosed,
          onLease: onLease,
          onSttResult: onSttResult,
        );
      } finally {
        if (generation == _generation && !_isListening) {
          await _stopEngines();
        }
      }
    });
  }

  Future<T> _exclusive<T>(Future<T> Function() operation) {
    final result = _engineOperation.then((_) => operation());
    _engineOperation = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Tears down whatever engines might be running. RemoteSttService.stop is
  /// serialized internally and settles provider usage; calling it
  /// unconditionally guarantees no ghost recorder or WebSocket can ever
  /// survive a transition, even from an unexpected path.
  Future<void> _stopEngines() async {
    _owner = null;
    _isListening = false;
    _soundLevel = 0.0;
    _usingRemote = false;
    final usingNative = _usingNative;
    _usingNative = false;
    _detachRemoteLevel();
    try {
      await _remote.stop();
    } catch (e) {
      debugPrint("[Speech] Remote stop failed");
    }
    if (usingNative) {
      try {
        await _speech.stop();
      } catch (_) {}
    }
  }

  Future<void> stopListening() {
    if (_disposed) return Future.value();
    // Invalidate callbacks first, then release the microphone.
    final generation = ++_generation;
    _cancelNativeStart();
    return _exclusive(() async {
      await _stopEngines();
      if (_disposed || generation != _generation) return;
      _finalizedText = "";
      _turnPrefix = "";
      _lastRawCumulative = "";
      _notifyNow();
    });
  }

  /// True when the remote capture's microphone is still live after a socket
  /// death — the socket can be reconnected without re-opening the mic, so
  /// the user's first words after the gap are buffered, never lost.
  bool get isRemoteSocketReconnectable => _usingRemote && _remote.isMicLive;

  /// Reconnects ONLY the provider socket of the active remote capture,
  /// keeping the microphone untouched. The capture never stopped, so no
  /// generation changes and every callback handed out stays valid. Returns
  /// false when the remote service could not re-establish the socket — the
  /// caller then falls back to a full engine restart.
  Future<bool> reconnectRemoteSocket() async {
    if (_disposed || !_usingRemote) return false;
    return _remote.reconnectSocket();
  }

  /// Rotates the provider socket of the active remote capture at the
  /// reserved-window boundary: the current socket is settled, closed and
  /// replaced by a freshly minted one — the microphone capture is NEVER
  /// touched, so chunks keep flowing through the rotation and the user's
  /// next word lands on the new socket instead of in a teardown gap. No
  /// generation changes; every callback handed out stays valid. Returns
  /// false when rotation failed — the caller decides between a full engine
  /// restart and ending the session.
  Future<bool> rotateRemoteSocket() async {
    if (_disposed || !_usingRemote) return false;
    return _remote.rotateSocket();
  }

  /// One line of live remote-capture health (socket state, mic state, frame /
  /// forward / transcript ages). The voice session prints this periodically
  /// so a session can never claim "listening" while audio frames have
  /// actually stopped flowing.
  String remoteHealthLine() => _remote.healthLine();

  void _onRemoteLevel() {
    if (!_usingRemote || _disposed) return;
    _notifyVisualLevel();
  }

  String _appendFinal(String span) {
    _finalizedText = _finalizedText.isEmpty ? span : "$_finalizedText $span";
    return _finalizedText;
  }

  String _withInterim(String span) =>
      _finalizedText.isEmpty ? span : "$_finalizedText $span";

  /// Marks the end of a VOICE user turn: everything captured so far belongs
  /// to the committed turn and must never appear in the text handed to the
  /// next one. The capture itself keeps running (continuous session) — this
  /// only moves the cumulative-text boundary.
  ///
  /// [committedText] is the raw cumulative text as it was last emitted when
  /// the turn committed; when omitted, the last emission is used (correct
  /// for both engines since their emissions are cumulative).
  void beginNewUserTurn({String? committedText}) {
    _turnPrefix = committedText ?? _lastRawCumulative;
    _finalizedText = "";
  }

  /// Applies the committed-turn guard to one raw cumulative emission,
  /// keeping [_finalizedText] in sync so a stripped span cannot re-leak
  /// through later emissions of the same turn.
  String _stripStale(String spoken) {
    final stale = _turnPrefix;
    if (stale.trim().isEmpty || spoken.isEmpty) return spoken;
    final remainder = VoiceTurnTracker.stripCommittedPrefix(spoken, stale);
    if (identical(remainder, spoken)) {
      // The fragment does not extend the committed turn's words: fresh
      // speech. Disarm so a repeated opening word can never be stripped
      // later in this turn. (The native plugin's cumulative text always
      // extends the committed span, so there the guard stays armed for as
      // long as its listen session lives.)
      _turnPrefix = "";
      return spoken;
    }
    _finalizedText = remainder;
    return remainder;
  }

  String _capitalize(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _cancelNativeStart();
    _detachRemoteLevel();
    unawaited(_exclusive(_stopEngines));
    _levelNotifications.dispose();
    super.dispose();
  }
}
