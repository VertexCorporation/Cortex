part of '../voice_test.dart';

extension _PlaybackTests on _VoiceSuite {
  void _registerPlayback() {
    test('a sustained mic surge cancels generation and drops late audio', () async {
      await startTestSession();
      var interruptions = 0;
      voiceService.configureFlow(
        modelIds: const [],
        onFlowTurn: (_, _) async {},
        onAssistantInterrupted: () => interruptions++,
      );
      voiceService.onAiStreamCallback('The assistant is explaining a plan.');
      await Future<void>.delayed(Duration.zero);
      mockSpeechService.remoteActive = true;
      mockSpeechService.level = .08;
      mockSpeechService.notifyListeners();
      mockSpeechService.level = .65;
      mockSpeechService.notifyListeners();
      fakeNow = fakeNow.add(const Duration(milliseconds: 110));
      mockSpeechService.level = .48;
      mockSpeechService.notifyListeners();
      expect(interruptions, 1);
      expect(voiceService.state, VoiceState.listening);
      mockSpeechService.emit('wait');
      voiceService.onAiStreamCallback('Stale answer.');
      voiceService.onAiResponseFinished();
      await Future<void>.delayed(Duration.zero);
      expect(voiceService.liveTranscript, 'wait');
      expect(mockFlutterTts.lastSpokenText, isNot('Stale answer.'));
    });

    test('Speaking logic queues sentences correctly', () async {
      await startTestSession();

      voiceService.onAiStreamCallback("Hello world");
      // No delimiter yet — nothing speaks.
      expect(mockFlutterTts.lastSpokenText, isNull);

      voiceService.onAiStreamCallback(". ");
      await Future<void>.delayed(Duration.zero);
      expect(mockFlutterTts.lastSpokenText, "Hello world.");

      voiceService.onAiStreamCallback("How are you?");
      await Future<void>.delayed(Duration.zero);
      expect(mockFlutterTts.lastSpokenText, "How are you?");

      voiceService.onAiResponseFinished();
      await Future<void>.delayed(Duration.zero);
      expect(mockFlutterTts.lastSpokenText, "How are you?");
    });

    test(
      'empty provider endpoint finalizes transcript buffered by earlier frames',
      () async {
        await startTestSession();
        mockSpeechService.emit('Please answer this already recognized question');
        mockSpeechService.emitStructured(
          const SttResult('', isFinal: true, isEndOfTurn: true),
        );

        await Future<void>.delayed(const Duration(milliseconds: 2300));

        expect(submittedTurns, [
          'Please answer this already recognized question',
        ]);
        expect(voiceService.state, VoiceState.processing);
      },
    );

    test(
      'delayed partial transcripts do not get cut by the fallback endpoint',
      () async {
        await startTestSession();
        mockSpeechService.emit('A complete thought with a delayed final frame');

        await Future<void>.delayed(const Duration(milliseconds: 1050));
        expect(submittedTurns, isEmpty);
        expect(voiceService.state, VoiceState.listening);

        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(submittedTurns, ['A complete thought with a delayed final frame']);
      },
    );

    test(
      'remote STT allows a 1.5 second network gap before fallback endpoint',
      () async {
        mockSpeechService.remoteActive = true;
        await startTestSession();
        mockSpeechService.emit('A remote transcript waiting for its final frame');

        await Future<void>.delayed(const Duration(milliseconds: 1550));
        expect(submittedTurns, isEmpty);
        expect(voiceService.state, VoiceState.listening);

        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(submittedTurns, [
          'A remote transcript waiting for its final frame',
        ]);
      },
    );

    test(
      'remote STT allows a 1.5 second network gap before fallback endpoint',
      () async {
        mockSpeechService.remoteActive = true;
        await startTestSession();
        mockSpeechService.emit('A remote transcript waiting for its final frame');

        await Future<void>.delayed(const Duration(milliseconds: 1550));
        expect(submittedTurns, isEmpty);
        expect(voiceService.state, VoiceState.listening);

        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(submittedTurns, [
          'A remote transcript waiting for its final frame',
        ]);
      },
    );

    test(
      'VoiceService resumes listening after AI finishes without re-minting',
      () async {
        await startTestSession();
        await voiceService.stopSession(); // Reset

        await startTestSession();
        final engineStarts = mockSpeechService.startCount;

        voiceService.onAiStreamCallback("Hello.");
        await Future<void>.delayed(Duration.zero);

        voiceService.onAiResponseFinished();

        // Wait for the 500ms resume delay.
        await Future<void>.delayed(const Duration(milliseconds: 600));

        expect(voiceService.state, VoiceState.listening);
        expect(mockSpeechService.isListening, true);
        expect(
          mockSpeechService.startCount,
          engineStarts,
          reason: 'the remote session is continuous — resume must not re-mint',
        );
      },
    );

    test(
      'TTS interruption generation: an interrupted queue never resumes',
      () async {
        await startTestSession();

        voiceService.onAiStreamCallback("First sentence.");
        await Future<void>.delayed(Duration.zero);
        expect(mockFlutterTts.lastSpokenText, "First sentence.");

        voiceService.onAiStreamCallback("Second sentence.");
        // Interrupt immediately: the queued sentence is invalidated before its
        // synthesis lands.
        voiceService.stopSpeaking();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(
          mockFlutterTts.lastSpokenText,
          "First sentence.",
          reason: 'the interrupted sentence must never play later',
        );
        expect(voiceService.state, VoiceState.listening);
      },
    );

    test('transcript-triggered barge-in keeps its first words without stopping capture', () async {
      await startTestSession();
      voiceService.onAiStreamCallback('The assistant is explaining a plan.');
      await Future<void>.delayed(Duration.zero);
      mockSpeechService.remoteActive = true;
      fakeNow = fakeNow.add(const Duration(milliseconds: 300));
      mockSpeechService.level = 0.8;
      mockSpeechService.notifyListeners();
      fakeNow = fakeNow.add(const Duration(milliseconds: 200));
      final stops = mockSpeechService.stopCount;
      mockSpeechService.emitStructured(
        const SttResult('wait please', isFinal: false, confidence: 0.95),
      );
      expect(voiceService.state, VoiceState.listening);
      expect(voiceService.liveTranscript, 'wait please');
      expect(mockSpeechService.stopCount, stops);
      mockSpeechService.emitStructured(
        const SttResult(
          'wait please explain that',
          isFinal: true,
          confidence: 0.95,
        ),
      );
      expect(voiceService.liveTranscript, 'wait please explain that');
    });

    test('barge-in: confident, non-echo speech during playback cuts audio and returns to listening', () async {
      await startTestSession();

      voiceService.onAiStreamCallback("The assistant is talking.");
      await Future<void>.delayed(Duration.zero);
      expect(voiceService.state, VoiceState.speaking);

      // Simulate the remote mic still open during playback (never muted): a
      // CONFIDENT multi-word transcript arrives that is NOT what the assistant
      // is saying, plus voice amplitude sustained past the 300 ms window.
      // The clock moves past the post-TTS echo window first: genuine user
      // speech never arrives inside the 250ms tail window.
      mockSpeechService.remoteActive = true;
      fakeNow = fakeNow.add(const Duration(milliseconds: 300));
      mockSpeechService.emitStructured(
        const SttResult('stop that please', isFinal: true, confidence: 0.9),
      );

      mockSpeechService.level = 0.8;
      mockSpeechService.notifyListeners();
      fakeNow = fakeNow.add(const Duration(milliseconds: 350));
      mockSpeechService.notifyListeners();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(
        voiceService.state,
        VoiceState.listening,
        reason: 'barge-in must immediately return to listening',
      );
      expect(
        mockFlutterTts.lastSpokenText,
        "The assistant is talking.",
        reason: 'no new audio may start after the interruption',
      );
      expect(
        mockSpeechService.stopCount,
        0,
        reason: 'the microphone capture is never torn down for barge-in',
      );
    });

    test('barge-in echo gate: the assistant\'s own words transcribing back never interrupt', () async {
      await startTestSession();

      voiceService.onAiStreamCallback("The capital of France is Paris.");
      await Future<void>.delayed(Duration.zero);
      expect(voiceService.state, VoiceState.speaking);

      // Speaker bleed: the assistant's own sentence, confidently transcribed
      // by the still-open mic, with loud amplitude sustained past the window.
      // The clock moves past the post-TTS echo window so the ECHO GATE is the
      // gate that rejects this, not the timing window.
      mockSpeechService.remoteActive = true;
      fakeNow = fakeNow.add(const Duration(milliseconds: 300));
      mockSpeechService.emitStructured(
        const SttResult(
          'the capital of France is Paris',
          isFinal: true,
          confidence: 0.95,
        ),
      );

      mockSpeechService.level = 0.8;
      mockSpeechService.notifyListeners();
      fakeNow = fakeNow.add(const Duration(milliseconds: 400));
      mockSpeechService.notifyListeners();
      await Future<void>.delayed(Duration.zero);

      expect(
        voiceService.state,
        VoiceState.speaking,
        reason: 'echo of the assistant may never barge in',
      );
      expect(mockFlutterTts.isSpeakingMock, false);
    });

    test(
      'low-confidence transcripts and single-word speaker echo are rejected',
      () async {
        await startTestSession();

        voiceService.onAiStreamCallback("I am explaining something long.");
        await Future<void>.delayed(Duration.zero);
        expect(voiceService.state, VoiceState.speaking);

        mockSpeechService.remoteActive = true;
        fakeNow = fakeNow.add(const Duration(milliseconds: 300));
        // Low confidence: the provider itself is unsure of these words.
        mockSpeechService.emitStructured(
          const SttResult('stop talking now', isFinal: true, confidence: 0.4),
        );
        // A single word from the assistant is still speaker echo.
        mockSpeechService.emitStructured(
          const SttResult('explaining', isFinal: true, confidence: 0.95),
        );

        mockSpeechService.level = 0.8;
        mockSpeechService.notifyListeners();
        fakeNow = fakeNow.add(const Duration(milliseconds: 400));
        mockSpeechService.notifyListeners();
        await Future<void>.delayed(Duration.zero);

        expect(
          voiceService.state,
          VoiceState.speaking,
          reason: 'neither weak-confidence nor single-word frames may barge in',
        );
      },
    );
  }
}
