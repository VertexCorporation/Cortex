part of '../voice_test.dart';

extension _FlowTests on _VoiceSuite {
  void _registerFlow() {
    test(
      'Flow Mode submits its hidden prompt under the same session identity',
      () async {
        await startTestSession();
        voiceService.setFlowMode(true);
        voiceService.startFlowWithPrompt('Begin the discussion.');

        expect(submittedTurns, ['Begin the discussion.']);
        expect(voiceService.isFlowActive, true);
        expect(
          voiceService.isSessionActive,
          true,
          reason: 'flow shares the voice session core',
        );
        expect(voiceService.state, VoiceState.processing);
      },
    );

    test('four failed Flow participants end the session without an endless request loop', () async {
      await startTestSession();
      var requests = 0;
      voiceService.configureFlow(
        modelIds: List.filled(4, 'cortex/auto'),
        onFlowTurn: (_, _) {
          requests++;
          throw StateError('provider unavailable');
        },
      );
      voiceService.startFlowWithPrompt('Discuss the topic.');
      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(requests, 4);
      expect(voiceService.isSessionActive, isFalse);
      expect(voiceService.lastEndReason, VoiceEndReason.error);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(requests, 4);
    });

    test('interrupting Flow cancels the next participant and keeps the live microphone', () async {
      await startTestSession();
      var requests = 0;
      voiceService.configureFlow(
        modelIds: List.filled(4, 'cortex/auto'),
        onFlowTurn: (_, _) {
          requests++;
        },
      );
      voiceService.startFlowWithPrompt('Discuss the topic.');
      voiceService.setAiGenerationComplete(true);
      final captureStarts = mockSpeechService.startCount;
      voiceService.interruptFlowAndListen();
      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(requests, 1);
      expect(voiceService.isSessionActive, isTrue);
      expect(voiceService.state, VoiceState.listening);
      expect(mockSpeechService.isListening, isTrue);
      expect(mockSpeechService.startCount, captureStarts);
      expect(voiceService.liveTranscript, isEmpty);
    });

    test('a double completion schedules exactly ONE flow rotation (no orphaned timer)', () async {
      await startTestSession();
      voiceService.setFlowMode(true);
      voiceService.isFlowActive = true;
      // Response text with no sentence delimiter: buffered, never spoken.
      voiceService.onAiStreamCallback('agent zero is speaking');
      await Future<void>.delayed(Duration.zero);

      // The generation completes twice in a row: only the LAST rotation
      // timer may survive — an orphaned timer would still fire and
      // double-advance the agents.
      voiceService.setAiGenerationComplete(true);
      voiceService.setAiGenerationComplete(true);

      expect(
        voiceService.currentFlowAgentIndex,
        1,
        reason: 'next participant is selected once before generation starts',
      );

      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(
        voiceService.currentFlowAgentIndex,
        1,
        reason: 'exactly one rotation may run for a double completion',
      );
      expect(
        submittedTurns,
        isEmpty,
        reason: 'Flow must never fabricate a user turn',
      );
    });

    test(
      'stopSession deterministically cancels a pending flow rotation',
      () async {
        await startTestSession();
        voiceService.setFlowMode(true);
        voiceService.isFlowActive = true;
        voiceService.onAiStreamCallback('next agent go');
        await Future<void>.delayed(Duration.zero);

        // Rotation timer is pending; the session ends BEFORE it fires.
        voiceService.setAiGenerationComplete(true);
        await voiceService.stopSession();

        await Future<void>.delayed(const Duration(milliseconds: 1200));

        expect(voiceService.isSessionActive, false);
        expect(voiceService.isFlowActive, false);
        expect(
          submittedTurns,
          isEmpty,
          reason: 'a stopped session may never submit a flow turn',
        );
      },
    );
  }
}
