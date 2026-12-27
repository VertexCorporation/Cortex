part of '../voice.dart';

extension _VoiceServiceTurns on VoiceService {
  void _turnsStartListening({BuildContext? context}) {
    final gen = _ensureSession();
    if (context != null) _lastContext = context;
    _silenceTimer?.cancel();
    _providerEndTurnTimer?.cancel();
    _providerEndTurnPending = false;
    _emptyNativeRestarts = 0;
    unawaited(_beginListening(gen));
  }

  bool get _turnsHasRecognizedText => _turns.hasText;

  void _turnsManualSubmit(BuildContext context) async {
    final gen = _activeGeneration;
    if (gen == null) return;
    _silenceTimer?.cancel();
    _providerEndTurnTimer?.cancel();
    _providerEndTurnTimer = null;
    _providerEndTurnPending = false;
    if (hasRecognizedText) {
      await _finalizeUserSpeech(gen);
    } else {
      // Nothing recognized: the user tapped Stop/Mic without speaking. The
      // capture is released (their explicit intent) and the state resets.
      debugPrint("[VoiceService] Manual stop with no text. Going to Idle.");
      await _speechService.stopListening();

      if (_isFlowInterrupted) {
        _restoreFlow();
      } else {
        _updateState(VoiceState.idle);
      }
    }
  }

  /// One STT emission arrived for the ACTIVE user turn. The engine text is
  /// cumulative since the turn boundary; the tracker owns the turn's buffer
  /// (echo-stripped, stale-guarded) and the silence timer is keyed to the
  /// turn it captured, so a timer from an already-committed turn can never
  /// finalize its successor.
  void _resetSilenceTimer(int gen) {
    if (gen != _activeGeneration) return;
    final turnId = _turns.currentTurnId;
    if (turnId == null) return;
    _liveTranscript = _turns.buffer;
    _isLiveUserMessage = true;
    _publishChanges();
    _armInactivityTimer(gen);
    _silenceTimer?.cancel();
    _providerEndTurnTimer?.cancel();
    _providerEndTurnTimer = null;
    final silenceDelay = _speechService.isRemoteActive
        ? VoiceService._remoteVoiceTurnSilence
        : VoiceService._voiceTurnSilence;
    _silenceTimer = Timer(silenceDelay, () {
      if (gen != _activeGeneration) return;
      if (turnId != _turns.currentTurnId) return; // this turn already ended
      VoiceTelemetry.mark('user speech endpoint detected');
      unawaited(_finalizeUserSpeech(gen, turnId: turnId));
    });
  }

  void _scheduleProviderEndTurn(int gen, int turnId) {
    if (gen != _activeGeneration || turnId != _turns.currentTurnId) return;
    _silenceTimer?.cancel();
    _providerEndTurnTimer?.cancel();
    _providerEndTurnTimer = Timer(VoiceService._providerEndTurnSettle, () {
      _providerEndTurnTimer = null;
      _providerEndTurnPending = false;
      if (gen != _activeGeneration || turnId != _turns.currentTurnId) return;
      VoiceTelemetry.mark('provider end-of-turn detected');
      unawaited(_finalizeUserSpeech(gen, turnId: turnId));
    });
  }

  /// End-of-turn: the silence timer fired, or the user pressed submit.
  /// Generation-guarded. The provider connection STAYS OPEN across turns —
  /// the continuous-session model (lower latency, barge-in support, one
  /// reserved window per provider session) — only the turn state changes.
  ///
  /// [turnId] keys this finalize to ONE user turn when driven by the silence
  /// timer; a timer that outlived its turn must never commit its successor's
  /// text (or an empty buffer) by accident.
  Future<void> _finalizeUserSpeech(int gen, {int? turnId}) async {
    if (gen != _activeGeneration) return;
    if (turnId != null && turnId != _turns.currentTurnId) return;

    // Check limits again before sending
    final context = _lastContext;
    if (context != null && context.mounted && !_checkLimits(context)) return;

    _silenceTimer?.cancel();
    _providerEndTurnTimer?.cancel();
    _providerEndTurnTimer = null;
    _providerEndTurnPending = false;
    _armInactivityTimer(gen);

    if (isTestMode) {
      _testModeTimer?.cancel();
      _updateState(VoiceState.processing);

      // Simulate processing delay
      _testModeTimer = Timer(const Duration(seconds: 1), () {
        if (gen != _activeGeneration) return;
        if (_state == VoiceState.processing) {
          debugPrint("[VoiceService] Test Mode: Simulated AI speaking start.");
          _updateState(VoiceState.speaking);

          // Simulate AI speaking duration
          _testModeTimer = Timer(const Duration(seconds: 4), () {
            if (gen != _activeGeneration) return;
            if (_state == VoiceState.speaking) {
              debugPrint(
                "[VoiceService] Test Mode: Simulated AI speaking done. Restarting loop.",
              );
              startListening(context: context);
            }
          });
        }
      });
      return;
    }

    if (_turns.buffer.trim().isEmpty) {
      // Silence during a Flow pause (interrupted but nothing said): the
      // AI-to-AI loop resumes automatically instead of hanging.
      if (isFlowActive && _state == VoiceState.listening) {
        debugPrint("[VoiceService] Silence detected during Flow. Resuming.");
        _restoreFlow();
        return;
      }

      if (_isFlowInterrupted) {
        _restoreFlow();
        return;
      }
      return;
    }

    _discardInterruptedReply = false;
    _firstAiChunkSeen = false;
    _bargeIn.reset();
    _updateState(VoiceState.processing);
    _firstSentenceSeen = false;
    _flowTurnCompleted = false;
    _aiGenerationComplete = false;
    _fullAiResponseBuffer.clear();
    _incomingTextBuffer.clear();

    // Commit the turn: exactly THIS turn's speech — the tracker guarantees
    // the buffer never contains words of previously committed turns.
    final String textToSend = _turns.commit();
    VoiceTelemetry.mark('STT final received');
    VoiceTelemetry.mark('STT final → chat request');

    // User speech is visible (breaks the flow loop temporarily; the user can
    // always intervene).
    _shouldNextMessageBeHidden = false;

    // THE TURN BOUNDARY: the conversation keeps the committed message
    // through the normal chat history; the voice accumulator starts empty
    // for the NEXT turn, and the engine's cumulative-text boundary moves
    // with it so "hello" can never grow into "hello how are you?".
    _turns.beginTurn();
    _speechService.beginNewUserTurn();

    _aiGenerationComplete = false;
    _isFlowInterrupted = false; // Reset flag on successful speech
    _emptyNativeRestarts = 0;

    if (isFlowActive) {
      _voiceTimer?.cancel();
      _flow.interruptForUser();
      currentFlowAgentIndex = FlowParticipant.blue.index;
      _publishChanges();
    }

    if (_onFinalSentence != null) {
      // Pass only user text to callback - voice system prompt is handled separately
      debugPrint('[VoiceService] sending committed voice turn');
      _onFinalSentence!(textToSend);
    }
  }

  // --- TTS Logic (Streaming) ---

  String? _flowVoiceId() =>
      isFlowActive ? _flowVoiceIds[currentFlowParticipant.index] : null;

  void _turnsOnAiStreamCallback(String chunk) {
    if (_discardInterruptedReply) return;
    final gen = _activeGeneration;
    if (gen == null) return; // No live session: nothing to speak into.
    if (chunk.trim().isNotEmpty) _consecutiveFlowFailures = 0;
    if (!_firstAiChunkSeen) {
      _firstAiChunkSeen = true;
      VoiceTelemetry.mark('first AI token received');
    }
    if (isFlowActive && _flow.phase == FlowPhase.thinking) {
      _flow.markAiSpeaking();
      _publishChanges();
    }
    final previous = isFlowActive
        ? FlowText.sanitize(_fullAiResponseBuffer.toString(), streaming: true)
        : _fullAiResponseBuffer.toString();
    _fullAiResponseBuffer.write(chunk);
    final visible = isFlowActive
        ? FlowText.sanitize(_fullAiResponseBuffer.toString(), streaming: true)
        : _fullAiResponseBuffer.toString();
    if (visible.startsWith(previous)) {
      _incomingTextBuffer.write(visible.substring(previous.length));
    }
    _liveTranscript = cleanSpeechText(visible);
    _isLiveUserMessage = false;
    _publishChanges();
    _armInactivityTimer(gen);
    _checkForSentences();
  }

  void _turnsOnAiResponseFinished() {
    if (_discardInterruptedReply) return;
    final gen = _activeGeneration;
    if (gen == null) return;
    _adaptiveSegmentTimer?.cancel();
    _adaptiveSegmentTimer = null;
    // Speak any remaining text in buffer
    if (_incomingTextBuffer.isNotEmpty) {
      String text = cleanSpeechText(_incomingTextBuffer.toString());

      if (text.trim().isNotEmpty) {
        _enqueueSentence(text);
      }
      _incomingTextBuffer.clear();
    }
    setAiGenerationComplete(true);
  }

  void _turnsSetAiGenerationComplete(bool complete) {
    if (_discardInterruptedReply) return;
    _aiGenerationComplete = complete;
    final gen = _activeGeneration;
    if (gen == null) return;

    // Limits inside the AI-to-AI flow loop stay enforced where they always
    // were: SendService fails the turn when the server refuses it, and the
    // session reacts through the ordinary lifecycle.

    if (complete && !_isSpeaking && _sentenceQueue.isEmpty) {
      if (isFlowActive) {
        if (_flow.phase == FlowPhase.idle || _flow.phase == FlowPhase.stopped) {
          _flow.begin(newGeneration: gen);
          _flow.beginAiTurn(currentFlowParticipant);
        }
        // A user turn is the first Blue response of a restarted round. The
        // normal send path has already persisted that user message; advance
        // only after Blue's audio has finished.
        if (_flow.phase == FlowPhase.userSpeaking) {
          _flow.beginAiTurn(FlowParticipant.blue);
          currentFlowAgentIndex = FlowParticipant.blue.index;
        }
        _advanceFlowAfterTurn(gen, _flow.generation);
        return;
      }

      // Edge case: generation finished but nothing was spoken (e.g. very
      // short answer or bug), or generation finished while we were idle.
      _voiceTimer?.cancel();
      _voiceTimer = Timer(const Duration(milliseconds: 500), () {
        if (gen != _activeGeneration) return;
        if (_state != VoiceState.idle && !isFlowActive) {
          _resumeListeningAfterTurn(gen);
        }
      });
    }
  }
}
