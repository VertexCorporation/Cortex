part of '../stt_remote.dart';

extension _RemoteSttServiceStartup on RemoteSttService {
  Future<bool> _startupStart({
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    void Function()? onCaptureReady,
    String? mode,
  }) {
    // Serialized with every other lifecycle operation: rapid repeated calls
    // can never open a second microphone or socket on top of the first — the
    // race that used to leave a ghost recorder streaming forever.
    return _exclusive(() async {
      try {
        return await _startInternal(
          onCaptureReady: onCaptureReady,
          onResult: onResult,
          onClosed: onClosed,
          onLease: onLease,
          mode: mode,
        );
      } catch (error) {
        _fail('START_FAILED', error);
        unawaited(_report());
        await _stopInternal();
        return false;
      }
    });
  }

  Future<bool> _openDynamicRoute(
    SttRoute route, {
    required AudioRecorder recorder,
    required int epoch,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
  }) async {
    final lease = _SpeechLease(
      token: route.token,
      sessionId: route.sessionId,
      provider: route.provider,
      model: route.model,
      routeId: route.routeId,
      allowanceVoiceSeconds: route.allowanceVoiceSeconds,
      remainingVoiceSeconds: route.remainingVoiceSeconds,
      reservedVoiceSeconds: route.reservedVoiceSeconds,
    );
    final opened = switch (route.provider) {
      'elevenlabs' => await _startElevenLabs(
        recorder: recorder,
        token: route.token,
        model: route.model,
        language: route.language,
        sessionId: route.sessionId,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
      'assemblyai' => await _startAssemblyAi(
        recorder: recorder,
        token: route.token,
        model: route.model,
        sessionId: route.sessionId,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
      _ => await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      ),
    };
    if (opened) {
      _announceLease(lease, onLease);
      return true;
    }
    await _abandonLease(lease);
    return false;
  }

  Future<bool> _startInternal({
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
    void Function(SttLease lease)? onLease,
    void Function()? onCaptureReady,
    String? mode,
  }) async {
    // Tear down before installing new callbacks: stop invalidates the
    // capture epoch and clears the active route and listeners.
    if (_socket != null || _recorder != null || _micSubscription != null) {
      await _stopInternal();
    }
    final int epoch = ++_epoch;
    dailyVoiceLimitReached = false;
    fallbackBlocked = false;
    // Every transcript that reaches the caller also refreshes the health
    // clock — "last transcript received" is one of the facts the health line
    // reports, and the watchdog's recovery decisions are auditable from it.
    void stampedOnResult(SttResult result) {
      _lastTranscriptAt = DateTime.now();
      if (result.language != null && result.confidence != null) {
        _languageState = _languageState.observe(
          result.language,
          result.confidence!,
        );
      }
      onResult(result);
    }

    // The active capture's plumbing is stored for socket-only reconnects.
    _activeOnResult = stampedOnResult;
    _activeOnClosed = onClosed;
    _activeOnLease = onLease;
    _activeMode = mode;
    _lastErrorMsgCode = null;
    _lastAudioSentAt = null;
    _lastMicFrameAt = null;
    _micOpenedAt = null;
    _lastTranscriptAt = null;
    _recorderState = null;
    _recoveringCapture = false;
    _pcmForwarded = false;
    _peakSinceHealth = 0.0;
    _closing = false;
    _pending.clear();
    _failedRouteProviders.clear();

    VoiceTelemetry.mark('STT permission check');
    final owner = FirebaseAuth.instance.currentUser;
    final auth = owner?.getIdToken().catchError((Object _) => null);
    final recorder = AudioRecorder();
    try {
      if (!await recorder.hasPermission()) {
        // Reported like any other failure. This one returns before a token is
        // ever needed, so without saying so explicitly a device that simply
        // never got microphone permission is invisible from the server —
        // indistinguishable from a tester who did not try.
        _fail("PERMISSION_DENIED");
        unawaited(_report());
        await recorder.dispose();
        return false;
      }
    } catch (e) {
      _fail("PERMISSION_CHECK_FAILED", e);
      unawaited(_report());
      await recorder.dispose();
      return false;
    }

    _recorder = recorder;
    if (_closing) {
      await _stopInternal();
      return false;
    }
    VoiceTelemetry.mark('STT permission granted');
    // Overlap only Firebase authentication with mic setup. No provider
    // request or usage reservation until the first PCM sample arrives.


    // ── 1. A microphone that is actually recording ──
    if (!await _openMicrophone(recorder, epoch: epoch, onClosed: onClosed)) {
      // Nothing further will be requested, so this failure would never reach
      // the server on its own — and a microphone that never yields audio is
      // exactly the failure worth seeing. Reported explicitly, without buying
      // anything.
      unawaited(_report());
      await _stopInternal();
      return false;
    }

    // The first real PCM frame is buffered while route selection runs.
    if (!_closing && epoch == _epoch && owner?.uid == FirebaseAuth.instance.currentUser?.uid) {
      onCaptureReady?.call();
    }

    // ── 2. Ask the role-based router for a sticky provider/model route. ──
    // The legacy provider endpoints remain the migration fallback while
    // deployments converge on the generic route function.
    final token = await auth;
    if (_closing || owner?.uid != FirebaseAuth.instance.currentUser?.uid) {
      await _stopInternal();
      return false;
    }
    VoiceTelemetry.mark('STT route auth ready');
    final dynamicRoute = await _fetchDynamicRoute(mode: mode, token: token);
    if (fallbackBlocked || (_closing && dynamicRoute == null)) {
      await _stopInternal();
      return false;
    }
    if (dynamicRoute != null) {
      final opened = await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: epoch,
        onResult: stampedOnResult,
        onClosed: onClosed,
        onLease: onLease,
      );
      if (opened) {
        return true;
      }
      _failedRouteProviders.add(dynamicRoute.provider);
      final retryRoute = await _fetchDynamicRoute(mode: mode);
      if (retryRoute != null &&
          await _openDynamicRoute(
            retryRoute,
            recorder: recorder,
            epoch: epoch,
            onResult: stampedOnResult,
            onClosed: onClosed,
            onLease: onLease,
          )) {
        return true;
      }
      if (fallbackBlocked) {
        await _stopInternal();
        return false;
      }
    }

    // ── 3. Legacy migration fallback: buy a Deepgram token. ──
    final lease = await _fetchToken(mode: mode);
    if (lease == null) {
      if (fallbackBlocked) {
        await _stopInternal();
        return false;
      }
      // Deepgram is out of tokens; AssemblyAI takes over the same live
      // microphone before the session is torn down.
      final assemblyLease = await _fetchAssemblyToken(mode: mode);
      if (assemblyLease != null) {
        final startedAssembly = await _startAssemblyAi(
          recorder: recorder,
          token: assemblyLease.token,
          model: assemblyLease.model ?? 'universal-3-5-pro',
          sessionId: assemblyLease.sessionId,
          epoch: epoch,
          onResult: stampedOnResult,
          onClosed: onClosed,
        );
        if (startedAssembly) {
          _announceLease(assemblyLease, onLease);
          return true;
        }
        // The minted takeover lease died with the failed connect: settle it
        // now, or its reserved window strands against the daily pool for the
        // rest of the day.
        await _abandonLease(assemblyLease);
      }
      _fail("NO_TOKEN");
      await _stopInternal();
      return false;
    }

    // ── 3. The socket. Speech captured while it opens is buffered, so the
    //       first word survives the round trip. ──
    final opened = await _openDeepgramSocket(
      lease: lease,
      epoch: epoch,
      onResult: stampedOnResult,
      onClosed: onClosed,
    );
    if (opened) {
      _announceLease(lease, onLease);
      return true;
    }
    // Deepgram's door did not open. The dead lease is settled FIRST and the
    // settle is AWAITED: the takeover below mints from the same daily pool,
    // and a still-standing reservation makes that pool look exhausted to the
    // server — the reservation stack that burned a tester's entire daily
    // allowance without a single real session.
    await _abandonLease(lease);
    final assemblyLease = await _fetchAssemblyToken(mode: mode);
    if (assemblyLease != null) {
      final startedAssembly = await _startAssemblyAi(
        recorder: recorder,
        token: assemblyLease.token,
        model: assemblyLease.model ?? 'universal-3-5-pro',
        sessionId: assemblyLease.sessionId,
        epoch: epoch,
        onResult: stampedOnResult,
        onClosed: onClosed,
      );
      if (startedAssembly) {
        _announceLease(assemblyLease, onLease);
        return true;
      }
      await _abandonLease(assemblyLease);
    }
    await _stopInternal();
    return false;
  }
}
