part of '../voice.dart';

extension _VoiceServiceFlow on VoiceService {
  void _flowToggleFlowMode() {
    if (isFlowMode) {
      isFlowMode = false;
      isFlowActive = false;
      _voiceTimer?.cancel();
      _flow.stop();
      _onAssistantInterrupted?.call();
      final gen = _activeGeneration;
      if (gen != null) unawaited(_haltAssistantSpeech(gen));
      currentFlowAgentIndex = 0;
      if (_activeGeneration != null) {
        _updateState(VoiceState.listening);
      }
      _publishChanges();
      return;
    }

    isFlowMode = true;
    isFlowActive = true;
    _flow.begin(newGeneration: (_activeGeneration ?? 0) + 1);
    currentFlowAgentIndex = FlowParticipant.blue.index;
    _isFlowInterrupted = false;
    _updateState(VoiceState.listening);
    _publishChanges();

    // Flow is layered on the existing Voice session. The microphone stays
    // alive so the user can interrupt any participant without a new session.
  }

  void _flowSetFlowMode(bool enabled) {
    if (isFlowMode == enabled) return;
    isFlowMode = enabled;
    isFlowActive = false;
    _voiceTimer?.cancel();
    if (!enabled) _flow.stop();
    currentFlowAgentIndex = 0;
    _publishChanges();
  }

  void _flowStartFlow() async {
    if (_activeGeneration == null) return;
    isFlowActive = true;
    isFlowMode = true;
    currentFlowAgentIndex = 0;
    _flow.begin(newGeneration: _activeGeneration!);
    _requestFlowTurn(_activeGeneration!);
  }

  void _flowStartFlowWithPrompt(String prompt) {
    // A flow turn needs the same session identity voice turns use; create it
    // if the overlay somehow started flow without one.
    final gen = _ensureSession();
    _discardInterruptedReply = false;
    _firstAiChunkSeen = false;
    isFlowActive = true;
    isFlowMode = true;
    currentFlowAgentIndex = 0;
    _flow.begin(newGeneration: gen);
    _fullAiResponseBuffer.clear();

    // Switch to "Processing" to show 1st agent thinking
    _updateState(VoiceState.processing);
    _updateVoiceParams(0); // Reset voice
    _armInactivityTimer(gen);

    // Legacy test/embedding seam: callers that have not supplied the new
    // participant callback still receive the original initial prompt once.
    if (_onFlowTurn != null) {
      _requestFlowTurn(gen);
    } else if (_onFinalSentence != null) {
      debugPrint("[VoiceService] Flow turn started (session $gen).");
      _onFinalSentence!(prompt);
    }
  }

  void _requestFlowTurn(int gen) {
    if (gen != _activeGeneration || !isFlowActive || _onFlowTurn == null) {
      return;
    }
    _discardInterruptedReply = false;
    _bargeIn.reset();
    _flowTurnCompleted = false;
    _aiGenerationComplete = false;
    _firstAiChunkSeen = false;
    _firstSentenceSeen = false;
    _fullAiResponseBuffer.clear();
    _incomingTextBuffer.clear();
    final participant = currentFlowParticipant;
    final modelId = _flowModelIds[participant.index];
    final flowGeneration = _flow.generation;
    _flow.beginAiTurn(participant);
    _updateState(VoiceState.processing);
    _armInactivityTimer(gen);
    debugPrint(
      '[VoiceService] Flow turn requested round=${_flow.round} participant=${participant.key} model=$modelId generation=$flowGeneration',
    );
    unawaited(
      Future<void>.sync(() => _onFlowTurn!(participant, modelId)).catchError((
        error,
      ) {
        debugPrint(
          '[VoiceService] Flow participant ${participant.key} failed',
        );
        if (gen == _activeGeneration && flowGeneration == _flow.generation) {
          _consecutiveFlowFailures++;
          if (_consecutiveFlowFailures >= FlowParticipant.values.length) {
            // A whole failed round must not mint requests forever.
            unawaited(_endSession(gen, VoiceEndReason.error));
            return;
          }
          _advanceFlowAfterTurn(gen, flowGeneration);
        }
      }),
    );
  }

  void _advanceFlowAfterTurn(int gen, int flowGeneration) {
    if (gen != _activeGeneration ||
        flowGeneration != _flow.generation ||
        !isFlowActive) {
      return;
    }
    if (_flowTurnCompleted) return;
    _flowTurnCompleted = true;
    final next = _flow.completeAi(expectedGeneration: flowGeneration);
    if (next == null) {
      _updateState(VoiceState.listening);
      _voiceTimer?.cancel();
      _voiceTimer = Timer(const Duration(milliseconds: 1400), () {
        if (gen != _activeGeneration ||
            !isFlowActive ||
            flowGeneration != _flow.generation) {
          return;
        }
        _flow.beginNextRound(expectedGeneration: flowGeneration);
        currentFlowAgentIndex = FlowParticipant.blue.index;
        _publishChanges();
        _requestFlowTurn(gen);
      });
      return;
    }
    currentFlowAgentIndex = next.index;
    _publishChanges();
    _voiceTimer?.cancel();
    _voiceTimer = Timer(const Duration(milliseconds: 220), () {
      if (gen != _activeGeneration ||
          !isFlowActive ||
          flowGeneration != _flow.generation) {
        return;
      }
      _requestFlowTurn(gen);
    });
  }

  void _flowInterruptFlowAndListen() async {
    final gen = _activeGeneration;
    if (gen == null) return;
    debugPrint(
      "[VoiceService] Interrupting Flow. Transitioning to Listen Mode.",
    );
    _isFlowInterrupted = true;
    _flow.interruptForUser();
    currentFlowAgentIndex = FlowParticipant.blue.index;
    _voiceTimer?.cancel();
    _discardInterruptedReply = true;
    _onAssistantInterrupted?.call();
    _aiGenerationComplete = false;
    _firstSentenceSeen = false;
    _turns.beginTurn();
    _speechService.beginNewUserTurn();
    _liveTranscript = '';
    _updateState(VoiceState.listening);
    _armInactivityTimer(gen);
    // Stop both remote and native playback and invalidate queued synthesis.
    await _haltAssistantSpeech(gen);
    if (gen != _activeGeneration) return;
    if (!_speechService.isListening) unawaited(_beginListening(gen));
  }

  /// Everything "the assistant must stop talking now" does, shared by the
  /// manual stop button and the automatic barge-in.
  Future<void> _haltAssistantSpeech(int gen) async {
    if (gen != _activeGeneration) return;
    _isSpeaking = false;
    _cancelPendingSpeech();
    _incomingTextBuffer.clear();
    await Future.wait([_remoteTts.stop(), _stopNativeTts()]);
  }

  /// Barge-in: the user started talking over the assistant. Stops the
  /// currently playing audio, invalidates every queued/in-flight TTS chunk of
  /// this generation, and returns to listening immediately — on a NEW user
  /// turn.
  ///
  /// The user's own words that were spoken DURING playback are already in
  /// the engine's cumulative text; they survive into the new turn through
  /// the tracker's echo filtering (assistant-bleed spans are stripped,
  /// genuine user words are not), while the previously COMMITTED turn can
  /// never be appended to — the tracker minted a fresh turn identity here.
  void _interruptForBargeIn(int gen) {
    if (gen != _activeGeneration || !_canBargeIn) return;
    debugPrint("[VoiceService] Barge-in (session $gen): cutting audio.");
    // Close the stream gate before cancellation can deliver a final chunk.
    _discardInterruptedReply = true;
    final interruptedText = _bargeIn.acceptedTranscript;
    _onAssistantInterrupted?.call();
    // Switch the transcript consumer synchronously so the result that triggered
    // interruption is accepted by SpeechService's following text callback.
    _turns.beginTurn();
    _liveTranscript = "";
    _isLiveUserMessage = true;
    if (isFlowActive) {
      _voiceTimer?.cancel();
      _flow.interruptForUser();
      currentFlowAgentIndex = FlowParticipant.blue.index;
    }
    _updateState(VoiceState.listening);
    _armInactivityTimer(gen);
    unawaited(_haltAssistantSpeech(gen));
    if (interruptedText.isNotEmpty) _onSttResult(gen, interruptedText);
  }

  void _flowStopSpeaking({BuildContext? context}) async {
    final gen = _activeGeneration;
    if (gen == null) return;

    await _haltAssistantSpeech(gen);
    if (gen != _activeGeneration) return;

    // [FIX] Hard Stop: Breaking the Flow Loop entirely on manual stop.
    isFlowActive = false;

    // Back to listening. On the remote engine the capture never stopped
    // (continuous session — no re-mint, no reconnect gap); the native
    // fallback stopped itself and is reopened by the resume path.
    _resumeListeningAfterTurn(gen);
  }

  void _restoreFlow() {
    debugPrint("[VoiceService] Resuming Flow after silence/interruption.");
    _isFlowInterrupted = false;
    final gen = _activeGeneration;
    if (gen != null && isFlowActive) _requestFlowTurn(gen);
  }
}
