part of '../voice.dart';

extension _VoiceServiceRecognition on VoiceService {
  // ===========================================================================
  // SESSION CORE: engine lifecycle, turn routing, reconnect, recycle,
  // allowance plumbing, timeouts. Everything is generation-guarded.
  // ===========================================================================

  /// Returns the active session generation, creating a fresh one when none is
  /// active. A fresh session starts with a clean slate of timers and flags.
  int _ensureSession() {
    final active = _activeGeneration;
    if (active != null) return active;
    final gen = ++_generation;
    _activeGeneration = gen;
    _discardInterruptedReply = false;
    _firstAiChunkSeen = false;
    _reconnectAttempts = 0;
    _consecutiveFlowFailures = 0;
    _emptyNativeRestarts = 0;
    _recyclePending = false;
    _lastPlaybackEndedAt = null;
    _sentenceSequence = 0;
    _bargeIn.reset();
    _echoFilter.reset();
    // A fresh session starts a fresh turn lifecycle: no fragment of any
    // earlier session/turn can survive into this one's buffers.
    _turns.beginSession(gen);
    lastEndReason = null;
    return gen;
  }

  /// Opens the capture for [gen] and moves to `listening` on success. On
  /// failure the session ends with a precise reason (allowance exhausted vs
  /// engine failure) so the overlay can explain itself.
  Future<void> _beginListening(int gen, {bool quiet = false}) async {
    if (gen != _activeGeneration || _startingCapture == gen) return;
    _startingCapture = gen;
    _silenceTimer?.cancel();
    if (!quiet) _updateState(VoiceState.connecting);
    _publishChanges();

    if (isTestMode) {
      _startingCapture = null;
      _testModeTimer?.cancel();
      _updateState(VoiceState.listening);
      _testModeTimer = Timer(const Duration(seconds: 3), () {
        if (gen != _activeGeneration) return;
        if (_state == VoiceState.listening) {
          debugPrint(
            "[VoiceService] Test Mode: Simulated user speech finished.",
          );
          unawaited(_finalizeUserSpeech(gen));
        }
      });
      return;
    }

    final started = await _restartEngine(gen);
    if (_startingCapture == gen) _startingCapture = null;

    if (gen != _activeGeneration) return;
    if (started) {
      _reconnecting = false;
      if (_state == VoiceState.connecting || (!quiet && _state == VoiceState.idle)) {
        _updateState(VoiceState.listening);
        VoiceTelemetry.mark(
          quiet ? 're-listening (reconnect)' : 'listening ready',
        );
      }
      _startHealthTimer(gen);
      _armInactivityTimer(gen);
      _publishChanges();
      // Recording setup owns the first microphone permission prompt. Never
      // request a microphone service before it succeeds or on every reconnect.
      if (gen == _activeGeneration && _foregroundGeneration != gen) {
        _foregroundGeneration = gen;
        final promoted = await _backgroundService.start();
        if (gen == _activeGeneration && promoted) {
          VoiceTelemetry.mark('voice foreground lifetime requested');
        }
      }
    } else {
      // Both engines failed: distinguish "daily allowance exhausted" (the
      // server refused the mint) from a real failure for the UI message.
      final reason = _speechService.remoteVoiceLimitReached
          ? VoiceEndReason.limit
          : VoiceEndReason.error;
      await _endSession(gen, reason);
    }
  }

  /// Opens the capture under this session's owner. Returns whether a capture
  /// actually started.
  Future<bool> _restartEngine(int gen) async {
    try {
      final teardown = _sessionTeardown;
      if (teardown != null) await teardown;
      if (gen != _activeGeneration) return false;
      return await _speechService.startListening(
        locale: _currentLocale,
        owner: isFlowMode ? SpeechOwner.flow : SpeechOwner.voice,
        onResult: (text) => _onSttResult(gen, text),
        onClosed: (info) => _handleSttClosed(gen, info),
        onLease: (lease) => _applyLease(gen, lease),
        onSttResult: (result) => _onSttStructuredResult(gen, result),
      );
    } catch (error) {
      debugPrint('[VoiceService] Speech capture failed to start');
      return false;
    }
  }

  /// Routes one STT result by session state:
  ///  * listening — ingested into the ACTIVE user turn (echo-stripped,
  ///    stale-guarded by the tracker) and re-arms the silence timer keyed to
  ///    that turn;
  ///  * speaking — ignored here: the text evidence that matters during
  ///    playback is the STRUCTURED frame (with the provider confidence),
  ///    which arrives via [_onSttStructuredResult] and feeds the barge-in
  ///    detector; echo-transcribed assistant words never leak into the
  ///    user's turn either way;
  ///  * processing/connecting — ignored (the turn is already in flight).
  void _onSttResult(int gen, String text) {
    if (gen != _activeGeneration || text.isEmpty) return;
    if (_canBargeIn && !_speechService.isRemoteActive) {
      // Native recognizers deliver text without a structured STT frame.
      _bargeIn.onUserTranscript(text: text);
      if (_bargeIn.shouldBargeIn) _interruptForBargeIn(gen);
      return;
    }
    if (_awaitingPostTtsTranscript && _state == VoiceState.listening) {
      _awaitingPostTtsTranscript = false;
      VoiceTelemetry.mark('post-TTS user audio reached STT');
    }
    switch (_state) {
      case VoiceState.listening:
        final turnId = _turns.currentTurnId;
        if (turnId == null) break;
        // The engine emission is cumulative since the turn boundary; the
        // tracker owns per-turn accumulation, echo stripping and the
        // stale-fragment guard.
        _turns.ingest(turnId: turnId, raw: text);
        _resetSilenceTimer(gen);
        if (_providerEndTurnPending) {
          _providerEndTurnPending = false;
          _scheduleProviderEndTurn(gen, turnId);
        }
        break;
      default:
        break;
    }
  }

  /// The structured remote frame behind every text result. While the
  /// assistant speaks it feeds the barge-in detector (confidence gate,
  /// word-count gate, echo fingerprint, post-TTS discard window — see
  /// [BargeInDetector]). In the other states the text path alone is enough.
  void _onSttStructuredResult(int gen, SttResult result) {
    if (gen != _activeGeneration) return;
    if (_canBargeIn) {
      if (result.text.isEmpty) return;
      _bargeIn.onUserTranscript(
        text: result.text,
        confidence: result.confidence,
      );
      // Final, confident non-echo speech can arrive after the level meter
      // has already fallen silent. The detector still vetoes playback echoes.
      final confirmed = (result.isFinal || result.isEndOfTurn) &&
          (result.confidence ?? 0) >= .85 &&
          _bargeIn.acceptedTranscript == result.text;
      if (confirmed || _bargeIn.shouldBargeIn) _interruptForBargeIn(gen);
    } else if (_state == VoiceState.listening) {
      // The structured event precedes its paired text callback in
      // SpeechService; _onSttResult consumes this flag after ingesting text.
      _providerEndTurnPending = result.isEndOfTurn;
      if (_providerEndTurnPending && result.text.trim().isEmpty) {
        // Deepgram can send a speech_final boundary with an empty transcript;
        // the finalized words are already buffered by the preceding frames.
        final turnId = _turns.currentTurnId;
        if (turnId != null) _scheduleProviderEndTurn(gen, turnId);
      }
    }
  }

  /// The remote socket closed on its own. The classification (see
  /// [SttCloseInfo]) decides the policy: fatal closes end the session —
  /// retrying a protocol error or undecodable audio stream cannot succeed —
  /// and every other close reconnects under the SAME generation, bounded per
  /// session, with the microphone preserved whenever it is still live.
  void _handleSttClosed(int gen, SttCloseInfo info) {
    if (gen != _activeGeneration || _reconnecting) return;

    if (info.isFatal) {
      debugPrint(
        "[VoiceService] STT closed fatally (session $gen): code=${info.closeCode} msg=${info.msgCode ?? info.closeReason ?? 'n/a'}.",
      );
      unawaited(_endSession(gen, VoiceEndReason.error));
      return;
    }
    if (_state == VoiceState.listening ||
        _state == VoiceState.connecting ||
        _state == VoiceState.speaking) {
      debugPrint(
        "[VoiceService] STT closed (session $gen, ${info.closeClass}) — reconnecting.",
      );
      unawaited(_reconnect(gen, info));
    }
  }

  Future<void> _reconnect(int gen, SttCloseInfo info) async {
    if (gen != _activeGeneration || _reconnecting) return;
    if (_reconnectAttempts >= VoiceService._maxReconnectsPerSession) {
      debugPrint("[VoiceService] Reconnect budget exhausted (session $gen).");
      if (_state == VoiceState.listening || _state == VoiceState.connecting) {
        await _endSession(gen, VoiceEndReason.error);
      }
      return;
    }
    _reconnecting = true;
    _reconnectAttempts++;

    final delay = _backoffFor(info, _reconnectAttempts);
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (gen != _activeGeneration) {
      _reconnecting = false;
      return;
    }

    // 1. Socket-only reconnect: the microphone never stopped — its chunks
    //    kept buffering through the gap, so the user's first word after it
    //    flows to the fresh socket instead of being lost to a re-open.
    bool started = false;
    if (_speechService.isRemoteSocketReconnectable) {
      started = await _speechService.reconnectRemoteSocket();
    }
    // 2. Full engine restart: native capture, dead microphone, or a socket
    //    that could not be re-established. If the daily pool was exhausted,
    //    the server refuses this mint and the restart falls back to native;
    //    if that fails too the session ends below.
    if (gen != _activeGeneration) {
      _reconnecting = false;
      return;
    }
    if (!started) {
      started = await _restartEngine(gen);
    }
    if (gen != _activeGeneration) {
      _reconnecting = false;
      return;
    }
    _reconnecting = false;
    if (!started) {
      final reason = _speechService.remoteVoiceLimitReached
          ? VoiceEndReason.limit
          : VoiceEndReason.error;
      await _endSession(gen, reason);
    } else if (_state == VoiceState.connecting) {
      _updateState(VoiceState.listening);
    }
  }

  /// Applies the server's mint response for the CURRENT window: the
  /// authoritative allowance numbers, and the reserved window that schedules
  /// the next provider socket rotation (the server re-checks the pool at each
  /// mint — that is what keeps the server authoritative even though the client
  /// holds the connection).
  ///
  /// `remainingVoiceSeconds` is the DAILY POOL after this window's
  /// reservation (the server reserves min(remaining, 300s) at mint), so 0 is
  /// its normal state right after the first mint of the day on free tier —
  /// not a leak and not an error.
  void _applyLease(int gen, SttLease lease) {
    if (gen != _activeGeneration) return;
    debugPrint(
      "[VoiceService] Lease (session $gen): provider=${lease.provider} allowance=${lease.allowanceVoiceSeconds} remaining=${lease.remainingVoiceSeconds} window=${lease.reservedVoiceSeconds}",
    );
    if (lease.allowanceVoiceSeconds != null) {
      voiceAllowanceSeconds = lease.allowanceVoiceSeconds;
    }
    if (lease.remainingVoiceSeconds != null) {
      remainingVoiceSeconds = lease.remainingVoiceSeconds;
    }
    final window = lease.reservedVoiceSeconds;
    if (window != null && window > 0) {
      _voiceWindowSeconds = window;
      _windowTimer?.cancel();
      _windowTimer = Timer(
        Duration(seconds: VoiceService.windowRecycleDelaySeconds(window)),
        () {
          if (gen != _activeGeneration) return;
          _recyclePending = true;
          _maybeRecycle(gen);
        },
      );
    }
    _startBudgetTicker(gen);
    _publishChanges();
  }

  /// Rotates the provider SOCKET at a TURN BOUNDARY once the reserved window
  /// is nearly exhausted — never mid-utterance (the user's first word must
  /// not land in a reconnect gap). Deferred while the user is speaking; the
  /// next boundary picks it up. The microphone capture is NEVER touched: the
  /// recorder keeps streaming while a freshly minted socket replaces the old
  /// one underneath it (the server re-checks the pool at every mint — that is
  /// the whole point of recycling). The native fallback has no window.
  void _maybeRecycle(int gen) {
    if (gen != _activeGeneration || !_recyclePending) return;
    if (_state != VoiceState.listening || hasRecognizedText) return;
    if (!_speechService.isRemoteActive) return;
    _recyclePending = false;
    debugPrint(
      "[VoiceService] Recycling STT connection at window boundary (session $gen).",
    );
    unawaited(
      _speechService.rotateRemoteSocket().then((rotated) async {
        if (gen != _activeGeneration || rotated) return;
        if (_speechService.remoteVoiceLimitReached) {
          // The server refused the re-mint: the daily pool is genuinely
          // empty. End with the limit reason — the honest, explained exit.
          // A full engine restart is deliberately NOT tried: it would tear
          // the healthy capture down only to bypass the server's allowance
          // contract on the native engine.
          debugPrint(
            "[VoiceService] Window rotation refused: daily allowance "
            "exhausted (session $gen).",
          );
          await _endSession(gen, VoiceEndReason.limit);
          return;
        }
        // Rotation failed for a non-limit reason (network): the socket is
        // gone and only a full engine restart can recover the line — the
        // microphone re-opens with it, which is acceptable exactly because
        // nothing less can recover a failed rotation. If that fails too the
        // session ends with the generic error.
        final started = await _restartEngine(gen);
        if (gen != _activeGeneration || started) return;
        await _endSession(gen, VoiceEndReason.error);
      }),
    );
  }

  /// Inactivity timeout: a session that produces nothing (no speech, no
  /// assistant audio) is an abandoned session and ends itself, so the daily
  /// pool cannot be burned by an open-but-forgotten Voice Mode.
  void _armInactivityTimer(int gen) {
    if (gen != _activeGeneration) return;
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(VoiceService._inactivityTimeout, () {
      if (gen != _activeGeneration) return;
      debugPrint("[VoiceService] Session $gen ended: inactivity timeout.");
      unawaited(_endSession(gen, VoiceEndReason.inactivity));
    });
  }

  /// Smooth local countdown between mints; the server's numbers stay
  /// authoritative at every mint and settlement.
  void _startBudgetTicker(int gen) {
    if (gen != _activeGeneration) return;
    _budgetTicker?.cancel();
    _budgetTicker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (gen != _activeGeneration) {
        _budgetTicker?.cancel();
        return;
      }
      final remaining = remainingVoiceSeconds;
      if (remaining != null && remaining > 0) {
        remainingVoiceSeconds = remaining > 5 ? remaining - 5 : 0;
        _publishChanges();
      }
    });
  }

  /// Turn boundary back into listening. On the remote engine the capture is
  /// continuous — nothing to reopen; the native fallback stopped itself after
  /// its last final, so it is restarted here.
  ///
  /// A NEW user turn starts here: the tracker mints its identity (the
  /// buffer starts empty — nothing of the committed turn can carry over)
  /// and the engine's cumulative-text boundary moves with it, flushing any
  /// echo finals the speaker dropped into the accumulator during playback.
  void _resumeListeningAfterTurn(int gen) {
    if (gen != _activeGeneration) return;
    _turns.beginTurn();
    _speechService.beginNewUserTurn();
    _liveTranscript = "";
    _isLiveUserMessage = true;
    _updateState(VoiceState.listening);
    if (!_speechService.isListening) {
      unawaited(_beginListening(gen, quiet: true));
    }
    _maybeRecycle(gen);
    _armInactivityTimer(gen);
  }
}
