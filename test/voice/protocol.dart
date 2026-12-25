part of '../voice_test.dart';

extension _ProtocolTests on _VoiceSuite {
  void _registerProtocol() {
    group('provider close classification (documented Deepgram close frames)', () {
      test('1011 with NET codes maps to the documented policies', () {
        // 1011/NET-0000: server-side fault → normal reconnect.
        expect(
          SttCloseInfo.classify(
            provider: 'deepgram',
            closeCode: 1011,
            msgCode: 'NET-0000',
          ),
          SttCloseClass.reconnect,
        );
        // 1011/NET-0001: the client went silent → retry fast.
        expect(
          SttCloseInfo.classify(
            provider: 'deepgram',
            closeCode: 1011,
            msgCode: 'NET-0001',
          ),
          SttCloseClass.reconnectImmediate,
        );
        // 1011/NET-0002: no-audio idle timeout → extended backoff.
        expect(
          SttCloseInfo.classify(
            provider: 'deepgram',
            closeCode: 1011,
            msgCode: 'NET-0002',
          ),
          SttCloseClass.reconnectExtended,
        );
      });

      test('NET-0002 is also recognized from the close reason alone', () {
        // The Error message does not always make it before the close frame;
        // the documented close reason carries `no_audio_timeout`.
        expect(
          SttCloseInfo.classify(
            provider: 'deepgram',
            closeCode: 1011,
            closeReason: 'Connection closed: no_audio_timeout',
          ),
          SttCloseClass.reconnectExtended,
        );
      });

      test('1002 and 1008 are fatal; unknown closes stay reconnectable', () {
        expect(
          SttCloseInfo.classify(provider: 'deepgram', closeCode: 1002),
          SttCloseClass.fatal,
          reason: 'protocol error: retrying the same stream cannot succeed',
        );
        expect(
          SttCloseInfo.classify(provider: 'deepgram', closeCode: 1008),
          SttCloseClass.fatal,
          reason: 'DATA-0000: audio the provider cannot decode fails again',
        );
        // Abnormal close with no close frame at all (network drop): the
        // historic reconnect behavior is preserved.
        expect(
          SttCloseInfo.classify(provider: 'deepgram'),
          SttCloseClass.reconnect,
        );
        expect(
          SttCloseInfo.classify(provider: 'assemblyai'),
          SttCloseClass.reconnect,
        );
      });

      test('1011 without further detail is NOT fatal', () {
        expect(
          SttCloseInfo.classify(provider: 'deepgram', closeCode: 1011),
          SttCloseClass.reconnect,
        );
      });
    });

    group('keep-alive supervision (only while audio is NOT flowing)', () {
      final base = DateTime(2026, 1, 1, 12);

      test('is due 4s after the last audio frame reached the socket', () {
        expect(
          RemoteSttService.keepAliveDue(
            provider: 'deepgram',
            lastAudioSentAt: base,
            now: base.add(const Duration(seconds: 3, milliseconds: 900)),
          ),
          isFalse,
        );
        expect(
          RemoteSttService.keepAliveDue(
            provider: 'deepgram',
            lastAudioSentAt: base,
            now: base.add(const Duration(seconds: 4)),
          ),
          isTrue,
        );
      });

      test('is due when no audio ever flowed, and only for Deepgram', () {
        expect(
          RemoteSttService.keepAliveDue(
            provider: 'deepgram',
            lastAudioSentAt: null,
            now: base,
          ),
          isTrue,
        );
        // AssemblyAI's protocol is different: no invented frames.
        expect(
          RemoteSttService.keepAliveDue(
            provider: 'assemblyai',
            lastAudioSentAt: base.subtract(const Duration(minutes: 5)),
            now: base,
          ),
          isFalse,
        );
      });
    });

    group('capture watchdog (mic frames must actually flow)', () {
      final base = DateTime(2026, 1, 1, 12);

      test('a flowing capture is never stalled', () {
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: base.subtract(const Duration(milliseconds: 500)),
            micOpenedAt: base.subtract(const Duration(minutes: 1)),
            now: base,
          ),
          isFalse,
        );
      });

      test('a capture that stopped delivering frames is stalled at 2s', () {
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: base.subtract(const Duration(seconds: 2)),
            micOpenedAt: base.subtract(const Duration(minutes: 1)),
            now: base,
          ),
          isTrue,
        );
      });

      test('a capture that was never opened is not a stall', () {
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: null,
            micOpenedAt: null,
            now: base,
          ),
          isFalse,
        );
      });

      test('before the first frame, the clock runs from the mic opening', () {
        // Opened 1s ago, no frame yet: the ordinary start probe still owns the
        // window — the watchdog must not race it.
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: null,
            micOpenedAt: base.subtract(const Duration(seconds: 1)),
            now: base,
          ),
          isFalse,
        );
        // Opened past the threshold with no frame ever: stalled.
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: null,
            micOpenedAt: base.subtract(const Duration(seconds: 2)),
            now: base,
          ),
          isTrue,
        );
      });

      test('a fresh frame overrides an old opening timestamp', () {
        // The mic opened long ago but delivered a frame just now: healthy.
        expect(
          RemoteSttService.captureStalled(
            lastMicFrameAt: base.subtract(const Duration(milliseconds: 100)),
            micOpenedAt: base.subtract(const Duration(hours: 1)),
            now: base,
          ),
          isFalse,
        );
      });
    });

    group('reconnect backoff policy', () {
      SttCloseInfo info(SttCloseClass closeClass) =>
          SttCloseInfo(provider: 'deepgram', closeClass: closeClass);

      test('immediate closes retry fast (250-500ms)', () {
        final delay = VoiceService.reconnectDelayFor(
          info(SttCloseClass.reconnectImmediate),
          1,
        );
        expect(delay, greaterThanOrEqualTo(const Duration(milliseconds: 250)));
        expect(delay, lessThanOrEqualTo(const Duration(milliseconds: 500)));
      });

      test('normal closes back off exponentially, capped at 3s', () {
        for (var attempt = 1; attempt <= 4; attempt++) {
          final delay = VoiceService.reconnectDelayFor(
            info(SttCloseClass.reconnect),
            attempt,
          );
          expect(delay, lessThanOrEqualTo(const Duration(seconds: 3)));
        }
        final first = VoiceService.reconnectDelayFor(
          info(SttCloseClass.reconnect),
          1,
        );
        final third = VoiceService.reconnectDelayFor(
          info(SttCloseClass.reconnect),
          3,
        );
        expect(third, greaterThan(first));
      });

      test('idle-timeout closes (NET-0002) get an extended backoff', () {
        final extended = VoiceService.reconnectDelayFor(
          info(SttCloseClass.reconnectExtended),
          1,
        );
        final normal = VoiceService.reconnectDelayFor(
          info(SttCloseClass.reconnect),
          1,
        );
        expect(extended, greaterThan(normal));
        expect(extended, lessThanOrEqualTo(const Duration(seconds: 6)));
      });

      test('fatal closes are never delayed (they never reconnect)', () {
        expect(
          VoiceService.reconnectDelayFor(info(SttCloseClass.fatal), 1),
          Duration.zero,
        );
      });
    });

    group('token mint refusals (non-JSON 5xx, 403 limit, 401 auth)', () {
      test(
        'ONLY the exact 403 + voice_daily_limit pair is a spent allowance',
        () {
          // The exact pair — the one case that means the daily pool is empty.
          expect(
            RemoteSttService.isDailyVoiceLimitRefusal(403, {
              'error': 'voice_daily_limit',
            }),
            isTrue,
          );

          // A 403 for any other reason (blocked key, quota) is not the pool.
          expect(
            RemoteSttService.isDailyVoiceLimitRefusal(403, {
              'error': 'forbidden',
            }),
            isFalse,
          );

          // An outage that happens to carry the limit body is not the pool: the
          // flag it would wrongly set disables the takeover AND drives the
          // user-facing limit sheet.
          expect(
            RemoteSttService.isDailyVoiceLimitRefusal(500, {
              'error': 'voice_daily_limit',
            }),
            isFalse,
          );

          // A refusal whose body did not parse (non-JSON crash page) can never
          // confirm the exact error code, so it is never the pool.
          expect(RemoteSttService.isDailyVoiceLimitRefusal(403, null), isFalse);

          // A success-shaped response is not a refusal at all.
          expect(
            RemoteSttService.isDailyVoiceLimitRefusal(200, {
              'error': 'voice_daily_limit',
            }),
            isFalse,
          );
        },
      );

      test('mintRefusalCode names 401/403 and collapses the 5xx family', () {
        expect(
          RemoteSttService.mintRefusalCode('deepgram', 500),
          'DEEPGRAM_MINT_HTTP_5XX',
        );
        // One code for the whole family: a cold-start OOM page and a gateway
        // timeout get the same response from us and stay greppable together.
        expect(
          RemoteSttService.mintRefusalCode('deepgram', 502),
          'DEEPGRAM_MINT_HTTP_5XX',
        );
        expect(
          RemoteSttService.mintRefusalCode('deepgram', 403),
          'DEEPGRAM_MINT_HTTP_403',
        );
        expect(
          RemoteSttService.mintRefusalCode('assemblyai', 401),
          'ASSEMBLYAI_MINT_HTTP_401',
        );
        // Unusual codes stay exact; no status at all is named as 0.
        expect(
          RemoteSttService.mintRefusalCode('deepgram', 402),
          'DEEPGRAM_MINT_HTTP_402',
        );
        expect(
          RemoteSttService.mintRefusalCode('deepgram', null),
          'DEEPGRAM_MINT_HTTP_0',
        );
      });

      test('refusalBodyPreview carries a crash page without crashing or bloating', () {
        // A cold-start 5xx is an HTML crash page: the preview must keep its
        // diagnosis (leading text) while collapsing it to one short line.
        const crashPage =
            '<!DOCTYPE html>\n<html>\n  <head>\n    <title>Server Error'
            '</title>\n  </head>\n  <body>\n    Function failed to load.\n  </body>\n</html>';
        final preview = RemoteSttService.refusalBodyPreview(crashPage);
        expect(preview, startsWith('<!DOCTYPE html>'));
        // Whitespace-collapsed to a single line, bounded so the piggybacked
        // failure report can never be inflated by a crash page.
        expect(preview, isNot(contains('\n')));
        expect(preview.length, lessThanOrEqualTo(160));

        // A JSON error body contributes its error string, nothing else.
        expect(
          RemoteSttService.refusalBodyPreview({
            'error': 'voice_daily_limit',
            'details': 'ignored',
          }),
          'voice_daily_limit',
        );

        // A non-string error falls through to the raw body rather than
        // casting anything.
        expect(
          RemoteSttService.refusalBodyPreview({'error': 7}),
          'unrecognized error object',
        );

        // No body at all is an empty preview, not a crash.
        expect(RemoteSttService.refusalBodyPreview(null), '');

        // A long error is truncated to the bound.
        final long = 'x' * 400;
        expect(RemoteSttService.refusalBodyPreview({'error': long}).length, 160);
      });

      test('decodeSpeechTokenResponse never throws or casts a crash page', () {
        // An HTML 5xx page decodes to null — the controlled-failure path, not
        // a type error mid-session.
        expect(
          decodeSpeechTokenResponse('<html><body>Function OOM</body></html>'),
          isNull,
        );

        // A JSON string body still decodes to its map.
        expect(
          decodeSpeechTokenResponse('{"token":"t","error":"e"}'),
          isA<Map<String, dynamic>>(),
        );

        // Structurally-JSON-but-not-an-object is not a token response.
        expect(decodeSpeechTokenResponse('[1,2,3]'), isNull);

        // Arbitrary non-string bodies (already-decoded maps pass through).
        expect(decodeSpeechTokenResponse(500), isNull);
        const map = {'token': 't'};
        expect(decodeSpeechTokenResponse(map), same(map));
      });
    });
  }
}
