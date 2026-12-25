// test/voice_test.dart
//
// VOICE/Flow LIFECYCLE INVARIANTS. The mocks simulate the engines; every
// test asserts an invariant that must hold under adversarial input:
//   * one session, one microphone, one callback set — ever;
//   * start/stop are idempotent under rapid repeated calls;
//   * stale callbacks from a dead session never mutate its successor;
//   * the continuous-session model never re-mints between turns;
//   * interrupted speech never resumes;
//   * reconnects are bounded;
//   * the server's allowance numbers are the ones the UI shows;
//   * only the exact 403 + voice_daily_limit refusal is a spent allowance
//     — an outage (401, non-JSON 5xx crash page) is never a spent one, and
//     a mint that never opened a socket never keeps its reservation.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/stt_remote.dart';
import 'package:cortex/chat/services/stt_route.dart';
import 'package:flutter_tts/flutter_tts.dart';

part 'voice/session.dart';
part 'voice/playback.dart';
part 'voice/reconnect.dart';
part 'voice/flow.dart';
part 'voice/protocol.dart';


// --- Mocks ---

class MockSpeechService extends SpeechService {
  int startCount = 0;
  int stopCount = 0;
  bool shouldFailStart = false;
  bool shouldThrowOnStart = false;
  Completer<void>? stopBarrier;
  bool _listening = false;
  double level = 0.0;
  bool remoteActive = false;
  bool micLive = false;
  bool shouldSucceedReconnect = true;
  int reconnectSocketCount = 0;
  bool shouldSucceedRotate = true;
  int rotateSocketCount = 0;
  bool remoteLimitReached = false;

  Function(String text)? onResultCallback;
  void Function(SttCloseInfo info)? onClosedCallback;
  void Function(SttLease lease)? onLeaseCallback;
  void Function(SttResult result)? onSttResultCallback;
  SpeechOwner? lastOwner;

  @override
  bool get isListening => _listening;
  @override
  bool get isRemoteActive => remoteActive;
  @override
  double get soundLevel => level;
  @override
  bool get isRemoteSocketReconnectable => remoteActive && micLive;

  @override
  Future<bool> startListening({
    required String locale,
    required Function(String text) onResult,
    SpeechOwner owner = SpeechOwner.dictation,
    VoiceLanguageState? languageState,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    void Function(SttResult result)? onSttResult,
  }) async {
    startCount++;
    if (shouldThrowOnStart) {
      throw PlatformException(code: 'speech_engine_unavailable');
    }
    lastOwner = owner;
    onClosedCallback = onClosed;
    onLeaseCallback = onLease;
    onSttResultCallback = onSttResult;
    if (shouldFailStart) return false;
    _listening = true;
    onResultCallback = onResult;
    return true;
  }

  @override
  Future<void> stopListening() async {
    stopCount++;
    final barrier = stopBarrier;
    if (barrier != null) await barrier.future;
    _listening = false;
    micLive = false;
  }

  @override
  bool get remoteVoiceLimitReached => remoteLimitReached;

  @override
  Future<bool> reconnectRemoteSocket() async {
    reconnectSocketCount++;
    if (!shouldSucceedReconnect) return false;
    return remoteActive && micLive;
  }

  @override
  Future<bool> rotateRemoteSocket() async {
    rotateSocketCount++;
    if (!shouldSucceedRotate) return false;
    return remoteActive && micLive;
  }

  void emit(String text) => onResultCallback?.call(text);

  void emitStructured(SttResult result) {
    onSttResultCallback?.call(result);
    onResultCallback?.call(result.text);
  }

  void emitClose(SttCloseInfo info) => onClosedCallback?.call(info);
}

class MockFlutterTts extends FlutterTts {
  String? lastSpokenText;
  VoidCallback? _startHandler;
  VoidCallback? _completionHandler;
  bool isSpeakingMock = false;
  bool shouldThrowOnSpeak = false;

  @override
  Future<dynamic> setSharedInstance(bool? shared) async => 1;

  @override
  Future<dynamic> setIosAudioCategory(
    IosTextToSpeechAudioCategory category,
    List<IosTextToSpeechAudioCategoryOptions> options, [
    IosTextToSpeechAudioMode mode = IosTextToSpeechAudioMode.defaultMode,
  ]) async => 1;

  @override
  Future<dynamic> awaitSpeakCompletion(bool? awaitCompletion) async => 1;

  @override
  Future<dynamic> setLanguage(String language) async => 1;

  @override
  void setStartHandler(VoidCallback callback) {
    _startHandler = callback;
  }

  @override
  void setCompletionHandler(VoidCallback callback) {
    _completionHandler = callback;
  }

  @override
  void setErrorHandler(Function(dynamic) handler) {}

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    lastSpokenText = text;
    if (shouldThrowOnSpeak) {
      throw PlatformException(code: 'audio_output_unavailable');
    }
    isSpeakingMock = true;
    if (_startHandler != null) _startHandler!();

    // Auto-complete immediately for testing logic flow
    Future.microtask(() {
      isSpeakingMock = false;
      if (_completionHandler != null) _completionHandler!();
    });
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    isSpeakingMock = false;
    return 1;
  }
}

void main() => _VoiceSuite().register();

class _VoiceSuite {
  late MockSpeechService mockSpeechService;
  late MockFlutterTts mockFlutterTts;
  late VoiceService voiceService;
  List<String> submittedTurns = [];

  // Deterministic clock for the barge-in windows: tests advance it
  // explicitly instead of sleeping real milliseconds.
  late DateTime fakeNow;

  Future<void> startTestSession() async {
    await voiceService.startSession(
      locale: 'en-US',
      onFinalSentence: (text) => submittedTurns.add(text),
    );
  }

  void register() {
    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
    });

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.vertex.cortex/voice_audio'),
            (call) async => null,
          );
      // Mock the channel used by FlutterTts
      const MethodChannel channel = MethodChannel('flutter_tts');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            return 1;
          });

      submittedTurns = [];
      fakeNow = DateTime(2026, 1, 1, 12, 0, 0);
      mockSpeechService = MockSpeechService();
      mockFlutterTts = MockFlutterTts();

      // Zero reconnect backoff: lifecycle tests exercise the policy, not the
      // wall-clock timing (the backoff policy itself is tested separately).
      voiceService = VoiceService(
        speechService: mockSpeechService,
        flutterTts: mockFlutterTts,
        clock: () => fakeNow,
        reconnectBackoff: (_, _) => Duration.zero,
      );
    });

    tearDown(() async {
      await voiceService.stopSession();
      voiceService.dispose();
    });

    _registerSession();

    _registerPlayback();

    _registerReconnect();

    _registerFlow();

    _registerProtocol();
  }
}
