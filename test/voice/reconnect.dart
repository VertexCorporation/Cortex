part of '../voice_test.dart';

extension _ReconnectTests on _VoiceSuite {
  void _registerReconnect() {
    test('provider socket loss reconnects the SOCKET only — microphone preserved — bounded per session', () async {
      await startTestSession();
      // The remote capture is live: socket up, microphone streaming.
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;
      final startsBefore = mockSpeechService.startCount;
      final stopsBefore = mockSpeechService.stopCount;

      const close = SttCloseInfo(
        provider: 'deepgram',
        closeClass: SttCloseClass.reconnect,
      );

      // The socket closes on its own three times: the session reconnects the
      // socket ALONE each time under the SAME generation — the microphone
      // and its callback set are never touched.
      mockSpeechService.emitClose(close);
      await Future<void>.delayed(Duration.zero);
      mockSpeechService.emitClose(close);
      await Future<void>.delayed(Duration.zero);
      mockSpeechService.emitClose(close);
      await Future<void>.delayed(Duration.zero);

      expect(mockSpeechService.reconnectSocketCount, 3);
      expect(
        mockSpeechService.startCount,
        startsBefore,
        reason: 'a socket-only reconnect never re-opens the capture',
      );
      expect(
        mockSpeechService.stopCount,
        stopsBefore,
        reason: 'a socket-only reconnect never tears the microphone down',
      );
      expect(voiceService.isSessionActive, true);
      expect(voiceService.state, VoiceState.listening);

      // The fourth close exceeds the per-session budget while still
      // listening: the session fails instead of looping forever.
      mockSpeechService.emitClose(close);
      await Future<void>.delayed(Duration.zero);
      expect(voiceService.isSessionActive, false);
      expect(voiceService.state, VoiceState.failed);
      expect(voiceService.lastEndReason, VoiceEndReason.error);
    });

    test('a fatal provider close (1002) ends the session without a single reconnect attempt', () async {
      await startTestSession();
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;
      final startsBefore = mockSpeechService.startCount;

      mockSpeechService.emitClose(
        const SttCloseInfo(
          provider: 'deepgram',
          closeCode: 1002,
          closeClass: SttCloseClass.fatal,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        mockSpeechService.reconnectSocketCount,
        0,
        reason: 'a protocol error must not burn the reconnect budget',
      );
      expect(
        mockSpeechService.startCount,
        startsBefore,
        reason: 'no engine restart either',
      );
      expect(voiceService.isSessionActive, false);
      expect(voiceService.state, VoiceState.failed);
      expect(voiceService.lastEndReason, VoiceEndReason.error);
    });

    test(
      'socket loss without a live microphone falls back to a full engine restart',
      () async {
        await startTestSession();
        // Remote capture dead (socket AND mic gone — e.g. mic error path).
        mockSpeechService.remoteActive = false;
        mockSpeechService.micLive = false;
        final startsBefore = mockSpeechService.startCount;

        mockSpeechService.emitClose(
          const SttCloseInfo(
            provider: 'deepgram',
            closeClass: SttCloseClass.reconnect,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(
          mockSpeechService.startCount,
          startsBefore + 1,
          reason: 'with no mic to preserve, the full engine restart is used',
        );
        expect(voiceService.isSessionActive, true);
        expect(voiceService.state, VoiceState.listening);
      },
    );

    test(
      'the server lease publishes the authoritative allowance numbers',
      () async {
        await startTestSession();
        mockSpeechService.onLeaseCallback?.call(
          const SttLease(
            provider: 'deepgram',
            sessionId: 'sess-1',
            allowanceVoiceSeconds: 120,
            remainingVoiceSeconds: 30,
            reservedVoiceSeconds: 120,
          ),
        );

        expect(voiceService.voiceAllowanceSeconds, 120);
        expect(voiceService.remainingVoiceSeconds, 30);
        expect(voiceService.voiceWindowSeconds, 120);
      },
    );

    test('window recycle scheduling never fires in the past', () {
      // The device failure: window=3 scheduled a recycle at 3-10 = -7s, which
      // fired the instant the lease arrived and killed the session.
      expect(VoiceService.windowRecycleDelaySeconds(1), 1);
      expect(VoiceService.windowRecycleDelaySeconds(3), 3);
      expect(VoiceService.windowRecycleDelaySeconds(10), 10);
      expect(VoiceService.windowRecycleDelaySeconds(11), 1);
      expect(VoiceService.windowRecycleDelaySeconds(120), 110);
      expect(VoiceService.windowRecycleDelaySeconds(300), 290);
      for (var window = 1; window <= 300; window++) {
        final delay = VoiceService.windowRecycleDelaySeconds(window);
        expect(delay, greaterThan(0), reason: 'window=$window fired in the past');
        expect(delay, lessThanOrEqualTo(window), reason: 'window=$window');
      }
    });

    test('a tiny end-of-pool window is never recycled before it opens (device regression: window=3)', () async {
      await startTestSession();
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;

      // The pool's literal last seconds, exactly as the failing device log:
      // allowance=120 remaining=0 window=3. The old `window - 10` timer
      // scheduled the recycle at -7s and tore the session down instantly.
      mockSpeechService.onLeaseCallback?.call(
        const SttLease(
          provider: 'deepgram',
          allowanceVoiceSeconds: 120,
          remainingVoiceSeconds: 0,
          reservedVoiceSeconds: 3,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(
        mockSpeechService.rotateSocketCount,
        0,
        reason: 'a small window runs its full length — no instant recycle',
      );
      expect(
        mockSpeechService.startCount,
        1,
        reason: 'no engine restart either — the capture was never touched',
      );
    });

    test('the window-boundary recycle rotates the SOCKET and never re-opens the microphone', () async {
      await startTestSession();
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;
      mockSpeechService.onLeaseCallback?.call(
        const SttLease(
          provider: 'deepgram',
          allowanceVoiceSeconds: 120,
          remainingVoiceSeconds: 0,
          reservedVoiceSeconds: 1,
        ),
      );

      // window=1 recycles at its END (never before): one real second.
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(mockSpeechService.rotateSocketCount, 1);
      expect(
        mockSpeechService.startCount,
        1,
        reason: 'rotation must never re-open the microphone',
      );
      expect(mockSpeechService.stopCount, 0);
      expect(voiceService.isSessionActive, true);
      expect(voiceService.state, VoiceState.listening);
    });

    test('a rotation refused by the daily limit ends the session without touching the capture', () async {
      await startTestSession();
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;
      mockSpeechService.shouldSucceedRotate = false;
      mockSpeechService.remoteLimitReached = true;
      mockSpeechService.onLeaseCallback?.call(
        const SttLease(
          provider: 'deepgram',
          allowanceVoiceSeconds: 120,
          remainingVoiceSeconds: 0,
          reservedVoiceSeconds: 1,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(mockSpeechService.rotateSocketCount, 1);
      expect(
        mockSpeechService.startCount,
        1,
        reason:
            'the limit ends the session; the healthy capture is never re-opened',
      );
      expect(voiceService.isSessionActive, false);
      expect(voiceService.lastEndReason, VoiceEndReason.limit);
    });

    test('a rotation that fails for a non-limit reason falls back to a full engine restart', () async {
      await startTestSession();
      mockSpeechService.remoteActive = true;
      mockSpeechService.micLive = true;
      mockSpeechService.shouldSucceedRotate = false;
      mockSpeechService.remoteLimitReached = false;
      mockSpeechService.onLeaseCallback?.call(
        const SttLease(
          provider: 'deepgram',
          allowanceVoiceSeconds: 120,
          remainingVoiceSeconds: 0,
          reservedVoiceSeconds: 1,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(mockSpeechService.rotateSocketCount, 1);
      expect(
        mockSpeechService.startCount,
        2,
        reason: 'last resort: only a full engine restart can recover the socket',
      );
      expect(voiceService.isSessionActive, true);
      expect(voiceService.state, VoiceState.listening);
    });
  }
}
