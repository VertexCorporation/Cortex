part of '../voice_test.dart';

extension _SessionTests on _VoiceSuite {
  void _registerSession() {
    test('ElevenLabs can finalize multiple turns without closing the mic', () {
      expect(RemoteSttService.elevenTurnSettings['commit_strategy'], 'vad');
      for (final text in ['Merhaba', 'Bir soru daha']) {
        final interim = RemoteSttService.parseElevenLabsTranscript(
          '{"message_type":"partial_transcript","text":"$text"}',
        );
        final result = RemoteSttService.parseElevenLabsTranscript(
          '{"message_type":"committed_transcript","text":"$text"}',
        );
        expect(interim?.isEndOfTurn, false);
        expect(result?.isFinal, true);
        expect(result?.isEndOfTurn, true);
        expect(result?.text, text);
      }
    });

    test('Initial state is idle and no session exists', () {
      expect(voiceService.state, VoiceState.idle);
      expect(voiceService.isSessionActive, false);
      expect(voiceService.lastEndReason, isNull);
    });

    test(
      'a speech startup exception ends connecting and permits retry',
      () async {
        mockSpeechService.shouldThrowOnStart = true;
        await startTestSession();
        expect(voiceService.state, VoiceState.failed);
        expect(voiceService.lastEndReason, VoiceEndReason.error);
        expect(voiceService.isSessionActive, isFalse);

        mockSpeechService.shouldThrowOnStart = false;
        await startTestSession();
        expect(voiceService.state, VoiceState.listening);
      },
    );

    test('a new capture waits for the previous audio teardown', () async {
      await startTestSession();
      final stopped = mockSpeechService.stopBarrier = Completer<void>();
      final stopping = voiceService.stopSession();
      final restarting = startTestSession();

      await Future<void>.delayed(Duration.zero);
      expect(voiceService.state, VoiceState.connecting);
      expect(mockSpeechService.startCount, 1);

      stopped.complete();
      await stopping;
      await restarting;
      expect(voiceService.state, VoiceState.listening);
      expect(mockSpeechService.startCount, 2);
    });

    test('native playback failure advances the sentence queue', () async {
      await startTestSession();
      mockFlutterTts.shouldThrowOnSpeak = true;
      voiceService.onAiStreamCallback('First sentence.');
      await Future<void>.delayed(Duration.zero);
      expect(mockFlutterTts.lastSpokenText, 'First sentence.');

      mockFlutterTts.shouldThrowOnSpeak = false;
      voiceService.onAiStreamCallback('Second sentence.');
      await Future<void>.delayed(Duration.zero);
      expect(mockFlutterTts.lastSpokenText, 'Second sentence.');
    });

    test(
      'rapid repeated startSession creates exactly ONE active session',
      () async {
        await startTestSession();
        await startTestSession();
        await startTestSession();
        expect(
          mockSpeechService.startCount,
          1,
          reason: 'a second startSession while active must be a no-op',
        );
        expect(voiceService.isSessionActive, true);
        expect(voiceService.state, VoiceState.listening);
        expect(
          mockSpeechService.lastOwner,
          SpeechOwner.voice,
          reason: 'voice mode captures the mic as the voice owner',
        );
      },
    );

    test(
      'rapid repeated stopSession is safe and always releases the microphone',
      () async {
        await startTestSession();
        await voiceService.stopSession();
        await voiceService.stopSession();
        await voiceService.stopSession();
        expect(voiceService.isSessionActive, false);
        expect(voiceService.state, VoiceState.idle);
        expect(mockSpeechService.isListening, false);
        expect(mockSpeechService.stopCount, greaterThanOrEqualTo(1));
        expect(mockFlutterTts.isSpeakingMock, false);
      },
    );

    test(
      'start/stop/start: a stale STT result from the dead session is dropped',
      () async {
        await startTestSession();
        final staleResult = mockSpeechService.onResultCallback;
        await voiceService.stopSession();

        await startTestSession();
        // The old session's callback fires late (an in-flight provider frame).
        // It must not feed the new session or submit a turn.
        staleResult?.call('Stale words from the previous session.');
        await Future<void>.delayed(Duration.zero);

        expect(
          voiceService.hasRecognizedText,
          false,
          reason: 'stale results must not mutate the new session',
        );
        expect(voiceService.liveTranscript, '');
        expect(submittedTurns, isEmpty);
      },
    );

    test('silence-timer finalization submits the turn exactly once and keeps the provider session open (continuous model)', () async {
      await startTestSession();
      final engineRestartsBefore = mockSpeechService.startCount;
      final engineStopsBefore = mockSpeechService.stopCount;

      mockSpeechService.emit('Hello world');
      expect(voiceService.liveTranscript, 'Hello world');

      // The fallback endpoint finalizes after a short, natural pause.
      await Future<void>.delayed(const Duration(milliseconds: 2250));

      expect(submittedTurns, ['Hello world']);
      expect(voiceService.state, VoiceState.processing);
      expect(
        mockSpeechService.stopCount,
        engineStopsBefore,
        reason: 'the continuous model never stops the engine between turns',
      );
      expect(
        mockSpeechService.startCount,
        engineRestartsBefore,
        reason: 'the continuous model never re-mints between turns',
      );
    });

    test(
      'provider end-of-turn submits after its extended transcript settle window',
      () async {
        await startTestSession();
        mockSpeechService.emitStructured(
          const SttResult(
            'Hello from the provider',
            isFinal: true,
            isEndOfTurn: true,
          ),
        );

        expect(voiceService.liveTranscript, 'Hello from the provider');
        expect(submittedTurns, isEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        expect(submittedTurns, isEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 700));

        expect(submittedTurns, ['Hello from the provider']);
        expect(voiceService.state, VoiceState.processing);
      },
    );

    test(
      'adaptive TTS waits 120 ms and keeps the unfinished last word',
      () async {
        await startTestSession();
        // Observe the actual timer requested by the service. Keep platform
        // futures on the normal test clock and avoid a wall-clock race.
        final timers = <Duration>[];
        runZoned(
          () => voiceService.onAiStreamCallback(
            'This is a long response clause that can be spoken soon',
          ),
          zoneSpecification: ZoneSpecification(
            createTimer: (self, parent, zone, duration, callback) {
              timers.add(duration);
              return parent.createTimer(zone, duration, callback);
            },
          ),
        );
        expect(timers, contains(const Duration(milliseconds: 120)));
        expect(mockFlutterTts.lastSpokenText, isNull);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(
          mockFlutterTts.lastSpokenText,
          'This is a long response clause that can be spoken',
        );
      },
    );

    test(
      'a session whose engines cannot start ends as failed, not stuck',
      () async {
        mockSpeechService.shouldFailStart = true;
        await voiceService.startSession(
          locale: 'en-US',
          onFinalSentence: (text) => submittedTurns.add(text),
        );
        expect(voiceService.isSessionActive, false);
        expect(voiceService.state, VoiceState.failed);
        expect(voiceService.lastEndReason, VoiceEndReason.error);
      },
    );
  }
}
