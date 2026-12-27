part of '../voice.dart';

extension _VoiceServiceLifecycle on VoiceService {
  /// Prints the remote capture's health line every few seconds while the
  /// session is live: socket state, mic state, recorder state, and the ages
  /// of the last received frame / forwarded chunk / transcript. With this
  /// line in the log a "listening" session with a dead capture path is
  /// impossible to miss — the exact failure real-device testing caught.
  void _startHealthTimer(int gen) {
    _healthTimer?.cancel();
    _healthTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (gen != _activeGeneration) {
        _healthTimer?.cancel();
        _healthTimer = null;
        return;
      }
      debugPrint("[VoiceHealth] ${_speechService.remoteHealthLine()}");
    });
  }

  void _cancelAllTimers() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _providerEndTurnTimer?.cancel();
    _providerEndTurnTimer = null;
    _providerEndTurnPending = false;
    _adaptiveSegmentTimer?.cancel();
    _adaptiveSegmentTimer = null;
    _voiceTimer?.cancel();
    _voiceTimer = null;
    _testModeTimer?.cancel();
    _testModeTimer = null;
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _windowTimer?.cancel();
    _windowTimer = null;
    _budgetTicker?.cancel();
    _budgetTicker = null;
    _healthTimer?.cancel();
    _healthTimer = null;
  }

  void _onSpeechStatusChange() {
    final gen = _activeGeneration;
    if (gen == null) return;

    if (_startingCapture == gen && _state == VoiceState.connecting &&
        _speechService.isRemoteActive) {
      _updateState(VoiceState.listening);
    }

    // 1. Barge-in sampling: the remote mic stays open while the assistant
    //    speaks, and level updates flow through here into the detector.
    //    The microphone is never muted during playback; the detector's
    //    gates (sustained amplitude + confident, non-echo transcript)
    //    decide what counts as the user talking over the audio.
    if (_canBargeIn && (_speechService.isRemoteActive || _speechService.isListening)) {
      _bargeIn.onLevel(_speechService.soundLevel);
      if (_bargeIn.shouldBargeIn) {
        _interruptForBargeIn(gen);
        return;
      }
    } else {
      _bargeIn.onLevel(0.0);
    }

    // 2. Native-fallback auto-stop (speech_to_text stops itself after
    //    silence): finalize the captured text if there is any, otherwise
    //    restart — the session continues, but a recognizer that keeps
    //    producing nothing must not tight-loop (bounded empty restarts).
    if (_startingCapture != gen && !_speechService.isListening &&
        !_speechService.isRemoteActive &&
        !_reconnecting &&
        _state == VoiceState.listening) {
      debugPrint(
        "[VoiceService] Native listener stopped (session $gen). hasText: $hasRecognizedText",
      );
      if (hasRecognizedText) {
        _emptyNativeRestarts = 0;
        // Native engines can stop before the user has finished a clause.
        // Keep the existing turn deadline even if the OS ends capture early.
        if (_silenceTimer?.isActive != true &&
            _providerEndTurnTimer?.isActive != true) {
          _resetSilenceTimer(gen);
        }
      } else if (_emptyNativeRestarts >= VoiceService._maxEmptyNativeRestarts) {
        _updateState(VoiceState.failed);
        unawaited(_endSession(gen, VoiceEndReason.error));
      } else {
        _emptyNativeRestarts++;
        unawaited(_beginListening(gen, quiet: true));
      }
    }
  }

  Future<bool> _initTts() async {
    if (kIsWeb) return false;
    try {
      await _flutterTts.setVolume(1.0);
      await _flutterTts.awaitSpeakCompletion(true);
      return true;
    } catch (error) {
      debugPrint('[VoiceService] Native TTS setup failed');
      return false;
    }
  }

  Future<void> _stopNativeTts() async {
    if (kIsWeb) return;
    try {
      await _flutterTts.stop().timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('[VoiceService] Native TTS stop failed');
    }
  }

  void _updateState(VoiceState newState) {
    if (_state != newState) {
      if (newState == VoiceState.listening &&
          _state == VoiceState.connecting &&
          !_listeningCuePlayed) {
        _listeningCuePlayed = true;
        VoiceInteractionSounds.listeningReady();
      }
      _state = newState;
      _publishChanges();
    }
  }

  Future<void> _lifecycleStartSession({
    DateTime? tappedAt,
    BuildContext? context,
    required String locale,
    required Function(String) onFinalSentence,
    String? systemPrompt,
    String? greeting,
  }) async {
    if (_activeGeneration != null) {
      debugPrint(
        "[VoiceService] startSession ignored: a session is already active.",
      );
      return;
    }

    // -------------------------------------------------------------------------
    // 1. LIMIT & CREDIT CHECK (Before starting)
    // -------------------------------------------------------------------------
    if (context != null && !_checkLimits(context)) return;

    _lastContext = context;
    _currentLocale = locale;
    _onFinalSentence = onFinalSentence;

    // Timing window for the whole session: every hop (mic frames, socket,
    // STT final, first AI token, sentence queue, TTS, playback) logs its
    // delta from this instant. Also warm the speech-synthesis endpoint
    // now: the container is scale-to-zero and its cold boot (~8s, measured)
    // used to sit on the critical path of the FIRST sentence. The warmup
    // request is rejected by the server within milliseconds — it boots the
    // container while the user is still speaking.
    VoiceTelemetry.begin(tappedAt: tappedAt);
    _listeningCuePlayed = false;
    VoiceTelemetry.mark('voice session opening');
    unawaited(_remoteTts.warmup());

    _isSpeaking = false;
    _liveTranscript = "";
    _cancelPendingSpeech();
    unawaited(_remoteTts.stop());
    _incomingTextBuffer.clear();
    _fullAiResponseBuffer.clear();

    // Microphone ownership: dictation must terminate before Voice Mode takes
    // the mic — SpeechService arbitration enforces it too, but the dictation
    // UI flag has to clear here or the composer stays in recording mode.
    if (context != null && context.mounted) {
      try {
        final inputProvider = context.read<InputProvider>();
        if (inputProvider.isVoiceRecording) {
          inputProvider.setVoiceRecording(false);
        }
      } catch (_) {
        // Provider not in scope (tests) — nothing to release.
      }
      FocusScope.of(context).unfocus();
      SystemChannels.textInput.invokeMethod('TextInput.hide');
    }

    // TTS configuration is not a microphone prerequisite. Start it without
    // waiting; only the foreground lifetime must precede capture on Android.
    unawaited(
      _flutterTts.setLanguage(locale).then<void>((_) {}).catchError((e) {
        debugPrint("[VoiceService] TTS Language Set Error");
      }),
    );

    final gen = _ensureSession();
    debugPrint(
      "[VoiceService] Session $gen starting (${isFlowMode ? "flow" : "voice"}).",
    );
    // Expose the startup state before the platform foreground bridge and
    // recorder/socket initialization begin. The orb can therefore stay
    // dormant immediately on entry instead of briefly implying readiness.
    _updateState(VoiceState.connecting);
    final teardown = _sessionTeardown;
    if (teardown != null) await teardown;
    if (gen != _activeGeneration) return;
    if (context != null && !context.mounted) {
      await stopSession();
      return;
    }
    await _beginListening(gen);
    if (greeting != null &&
        gen == _activeGeneration &&
        _state == VoiceState.listening &&
        _liveTranscript.isEmpty) {
      setAiGenerationComplete(false);
      onAiStreamCallback(greeting);
      onAiResponseFinished();
    }
  }

  bool _checkLimits(BuildContext context) {
    final session = context.read<ChatSessionProvider>();

    // Check Chat Limits (e.g. free user max messages)
    if (session.chatLimitManager?.isLimitExceeded(
          context.read<ConversationProvider>().messages,
        ) ==
        true) {
      debugPrint("[VoiceService] Chat limit exceeded. Stopping.");
      stopSession();
      return false;
    }

    // Do not block a new session from the locally cached allowance snapshot.
    // The cache can lag behind a Play Store entitlement upgrade or a server
    // settlement/refund, which made paid accounts appear to have exhausted
    // their daily pool. Fulcrum checks the authoritative tier and usage before
    // minting every STT lease and returns the explicit voice_daily_limit code
    // only when the pool is truly empty. The cached values remain useful for
    // display, but they are not an authorization decision.

    // Credits: generation-time charging stays authoritative in the send
    // pipeline (sendMessage charges the LLM turn exactly once); speech-layer
    // credits are settled by the voice endpoints themselves.
    return true;
  }

  Future<void> _lifecycleStopSession({
    bool resetState = true,
    VoiceEndReason reason = VoiceEndReason.user,
  }) async {
    final gen = _activeGeneration;
    _activeGeneration = null;
    lastEndReason ??= reason;
    final teardown = _releaseSessionAudio();

    _cancelAllTimers();
    if (resetState) _updateState(VoiceState.idle);

    _cancelPendingSpeech();
    _liveTranscript = "";
    _isSpeaking = false;
    _reconnecting = false;
    _bargeIn.reset();
    _echoFilter.reset();
    _turns.reset();

    // stopSession stops everything, including a running flow loop.
    isFlowActive = false;
    _flow.stop();
    currentFlowAgentIndex = FlowParticipant.blue.index;
    _incomingTextBuffer.clear();
    _fullAiResponseBuffer.clear();
    if (gen != null) {
      debugPrint("[VoiceService] Session $gen ended ($reason).");
      _publishChanges();
    }
    await teardown;
  }

  Future<void> _releaseSessionAudio() async {
    final pending = _sessionTeardown;
    if (pending != null) return pending;
    final teardown = () async {
      try {
        await Future.wait([
          _speechService.stopListening(),
          _stopNativeTts(),
          _remoteTts.stop(),
        ]);
      } catch (error) {
        debugPrint('[VoiceService] Audio teardown failed');
      } finally {
        await _remoteTts.releaseDuplex();
        await AndroidVoiceRoute.setActive(false);
        await IosVoiceAudioSession.deactivate();
        await _backgroundService.stop();
      }
    }();
    _sessionTeardown = teardown;
    try {
      await teardown;
    } finally {
      _sessionTeardown = null;
    }
  }

  /// Terminal path for lifecycle-driven ends (engine failure, inactivity,
  /// daily limit, app background): records the reason and terminal state,
  /// then performs the standard teardown WITHOUT overwriting the terminal
  /// state — `stopSession`'s idle reset must not erase the failure the UI is
  /// about to explain.
  Future<void> _endSession(int gen, VoiceEndReason reason) async {
    if (gen != _activeGeneration) return;
    lastEndReason = reason;
    final terminalFailed =
        reason == VoiceEndReason.limit || reason == VoiceEndReason.error;
    if (terminalFailed) _updateState(VoiceState.failed);
    await stopSession(resetState: !terminalFailed, reason: reason);
  }
}
