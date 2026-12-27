part of '../speech.dart';

extension _SpeechServiceRecognition on SpeechService {
  Future<bool> _startListening({
    required int generation,
    required String locale,
    required Function(String text) onResult,
    required SpeechOwner owner,
    VoiceLanguageState? languageState,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    void Function(SttResult result)? onSttResult,
  }) async {
    await _stopEngines();
    if (_disposed || generation != _generation) return false;

    _owner = owner;
    _finalizedText = "";
    _turnPrefix = "";
    _lastRawCumulative = "";

    final mode = owner == SpeechOwner.flow ? 'flow' : 'voice';

    // 2. Voice/Flow: remote first.
    if (owner != SpeechOwner.dictation) {
      // The app/device locale is a soft prior in automatic mode. It informs
      // the route selector without forcing a provider or reconnecting when a
      // later transcript supplies stronger language evidence.
      final language = locale.split(RegExp(r'[-_]')).first.toLowerCase();
      _remote.setLanguageState(
        languageState ?? VoiceLanguageState(currentLanguage: language),
      );
      final startedRemote = await _remote.start(
        onCaptureReady: () {
          if (_disposed || generation != _generation) return;
          _usingRemote = true;
          _isListening = true;
          _attachRemoteLevel();
          _notifyNow();
        },
        onResult: (result) {
          if (_disposed || generation != _generation || !_usingRemote) return;
          // The structured frame behind the text (confidence included) —
          // Voice Mode's barge-in gating reads it. Dictation callers pass
          // no handler and pay nothing for it.
          onSttResult?.call(result);
          if (!SpeechService.shouldAccumulateRemoteTranscript(result)) return;
          final rawCumulative = result.isFinal
              ? _appendFinal(result.text)
              : _withInterim(result.text);
          _lastRawCumulative = rawCumulative;
          onResult(_capitalize(_stripStale(rawCumulative)));
        },
        onClosed: (info) {
          if (_disposed || generation != _generation) return;
          // A socket that died on top of a LIVE microphone is recoverable:
          // the capture keeps streaming (chunks buffer in the remote
          // service) and the session reconnects the socket alone, so the
          // logical capture — and everything keyed on it, like barge-in
          // level sampling — stays alive. Only a capture with no
          // microphone left is actually dead.
          if (!_remote.isMicLive) {
            _usingRemote = false;
            _isListening = false;
            _detachRemoteLevel();
          }
          onClosed?.call(info);
          _notifyNow();
        },
        onLease: (lease) {
          if (!_disposed && generation == _generation) onLease?.call(lease);
        },
        mode: mode,
      );

      if (_disposed || generation != _generation) {
        return false;
      }

      if (startedRemote) {
        _usingRemote = true;
        _isDeviceSupported = true;
        _isListening = true;
        _attachRemoteLevel();
        _notifyNow();
        return true;
      }
      _usingRemote = false;
      _isListening = false;
      _detachRemoteLevel();
    }

    if (owner != SpeechOwner.dictation && _remote.fallbackBlocked) {
      return false;
    }

    // 3. Native path: always for dictation, the fallback for voice/flow.
    if (!_isDeviceSupported) return false;

    if (!_speech.isAvailable) {
      bool initSuccess = false;
      try {
        initSuccess = await _initializeDevice();
      } on MissingPluginException {
        debugPrint("Native speech recognition is unavailable");
        _isDeviceSupported = false;
        _notifyNow();
        return false;
      } catch (e) {
        debugPrint("Speech initialization failed in startListening");
        return false;
      }

      if (_disposed || !initSuccess || generation != _generation) {
        return false;
      }
    }

    // Locale mapping (app language → installed recognizer locale, English
    // fallback) happens here so BOTH dictation and the native fallback of
    // Voice/Flow honor the application language.
    final localeId = await _resolveNativeLocaleId(locale);
    if (_disposed || generation != _generation) return false;

    final startup = _nativeStart = Completer<bool>();
    _usingNative = true;
    try {
      // listen() returns even if the platform rejected the request. The
      // status callback is the acknowledgment that the recognizer is live.
      final started = await _speech
          .listen(
            localeId: localeId,
            pauseFor: owner == SpeechOwner.dictation
                ? null
                : const Duration(milliseconds: 2600),
            onResult: (result) {
              if (_disposed || generation != _generation) return;
              final rawCumulative = result.recognizedWords;
              _lastRawCumulative = rawCumulative;
              onResult(_capitalize(_stripStale(rawCumulative)));
            },
            onSoundLevelChange: (level) {
              if (_disposed || !_isListening || generation != _generation) {
                return;
              }
              final normalized = ((level + 10) / 20).clamp(0.0, 1.0).toDouble();
              // Tiny microphone noise changes are not visually distinguishable. Skip
              // them before the frame coalescer to reduce scheduling work further.
              if ((normalized - _soundLevel).abs() < 0.005) return;
              _soundLevel = normalized;
              _notifyVisualLevel();
            },
            listenOptions: SpeechListenOptions(
              cancelOnError: true,
              listenMode: ListenMode.dictation,
              partialResults: true,
            ),
          )
          .then((_) => startup.future)
          .timeout(SpeechService._nativeListenTimeout);
      if (_disposed ||
          generation != _generation ||
          !started ||
          _speech.lastError != null ||
          !_speech.isListening) {
        return false;
      }
      _isListening = true;
      _notifyNow();
      return true;
    } catch (e) {
      debugPrint('[Speech] Native recognizer failed to start');
      return false;
    } finally {
      _nativeStart = null;
    }
  }

  void _cancelNativeStart() {
    final startup = _nativeStart;
    if (startup != null && !startup.isCompleted) startup.complete(false);
  }
}
