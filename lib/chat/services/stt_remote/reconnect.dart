part of '../stt_remote.dart';

extension _RemoteSttServiceReconnect on RemoteSttService {
  void _startKeepAlive(int epoch) {
    _stopKeepAlive();
    _keepAliveTimer = Timer.periodic(RemoteSttService.keepAliveInterval, (_) {
      if (epoch != _epoch) {
        _stopKeepAlive();
        return;
      }
      final socket = _socket;
      if (socket == null || socket.readyState != WebSocket.open) return;
      if (_provider == 'elevenlabs') return;
      if (!RemoteSttService.keepAliveDue(
        provider: _provider,
        lastAudioSentAt: _lastAudioSentAt,
        now: DateTime.now(),
      )) {
        return;
      }
      try {
        socket.add(jsonEncode({'type': 'KeepAlive'}));
        debugPrint(
          "[RemoteStt] KeepAlive sent (no audio for "
          "${RemoteSttService.keepAliveInterval.inSeconds}s).",
        );
      } catch (e) {
        debugPrint("[RemoteStt] KeepAlive failed");
      }
    });
  }

  void _stopKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
  }

  Future<bool> _reconnectSocketInternal() async {
    final onResult = _activeOnResult;
    final onClosed = _activeOnClosed;
    final onLease = _activeOnLease;
    if (onResult == null || !isMicLive) return false;

    // The socket is alive — nothing to do (a newer start may have landed
    // while this reconnect was queued behind it).
    final alive = _socket;
    if (alive != null && alive.readyState == WebSocket.open) return true;
    if (_closing) return false;

    // The dead socket's provider session still has to be settled before
    // the mint below replaces its identity, or its usage is never booked.
    final startedAt = _sessionStartedAt;
    await _settleUsage(
      provider: _provider,
      sessionId: _sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    final dead = _socket;
    _socket = null;
    try {
      await dead?.close();
    } catch (_) {}

    final epoch = _epoch;
    // Re-mint the sticky catalog route first. Only a failed route/provider
    // recovery falls through to the legacy provider walk.
    final dynamicRoute = await _fetchDynamicRoute(mode: _activeMode);
    final recorder = _recorder;
    if (dynamicRoute != null && recorder != null) {
      if (await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
        onLease: onLease,
      )) {
        return true;
      }
      if (fallbackBlocked) {
        return false;
      }
    }
    // A fresh legacy token — the old one died with the socket. Deepgram first,
    // then the AssemblyAI takeover, mirroring the migration fallback.
    final lease = await _fetchToken(mode: _activeMode);
    if (lease != null) {
      final opened = await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      );
      if (opened) {
        _announceLease(lease, onLease);
        return true;
      }
      // The re-minted lease died with the failed connect: settle it before
      // any further mint, or its reserved window strands against the pool.
      await _abandonLease(lease);
    }
    // When the daily pool is exhausted the takeover mint draws from the
    // same empty pool: a pointless request that would also report the limit
    // state as if it were new.
    if (!fallbackBlocked) {
      final assemblyLease = await _fetchAssemblyToken(mode: _activeMode);
      if (assemblyLease != null && recorder != null) {
        final started = await _startAssemblyAi(
          recorder: recorder,
          token: assemblyLease.token,
          model: assemblyLease.model ?? 'universal-3-5-pro',
          sessionId: assemblyLease.sessionId,
          epoch: epoch,
          onResult: onResult,
          onClosed: onClosed,
        );
        if (started) {
          _announceLease(assemblyLease, onLease);
          return true;
        }
        await _abandonLease(assemblyLease);
      }
    }

    // The socket could not be re-established; the caller falls back to a
    // full engine restart (which also settles the surviving capture).
    _fail("RECONNECT_FAILED", "socket-only reconnect could not mint/open");
    return false;
  }

  Future<bool> _reconnectRotateSocket() => _exclusive(_rotateSocketInternal);

  Future<bool> _rotateSocketInternal() async {
    final onResult = _activeOnResult;
    final onClosed = _activeOnClosed;
    final onLease = _activeOnLease;
    if (onResult == null || !isMicLive) return false;
    if (_closing) return false;

    // Settle the outgoing socket's provider session BEFORE the mint below
    // replaces its identity, or its usage is never booked (mirrors the
    // reconnect path).
    final startedAt = _sessionStartedAt;
    await _settleUsage(
      provider: _provider,
      sessionId: _sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    // Retire the outgoing socket's handlers FIRST — otherwise its onDone
    // classifies this deliberate close as an unexpected death and fires a
    // second reconnect on top of the rotation.
    _socketGen++;
    final outgoing = _socket;
    _socket = null;
    try {
      await outgoing?.close();
    } catch (_) {}

    // A fresh sticky catalog route for the new socket. When the daily pool is exhausted
    // the mint is refused and the AssemblyAI takeover is pointless — its
    // mint draws from the same empty pool — so the rotation fails and the
    // caller ends the session with the limit reason.
    final dynamicRoute = await _fetchDynamicRoute(mode: _activeMode);
    final recorder = _recorder;
    if (dynamicRoute != null && recorder != null) {
      if (await _openDynamicRoute(
        dynamicRoute,
        recorder: recorder,
        epoch: _epoch,
        onResult: onResult,
        onClosed: onClosed,
        onLease: onLease,
      )) {
        VoiceTelemetry.mark('STT socket rotated (${dynamicRoute.provider})');
        return true;
      }
      if (fallbackBlocked) return false;
    }
    final lease = await _fetchToken(mode: _activeMode);
    if (lease != null) {
      final epoch = _epoch;
      final opened = await _openDeepgramSocket(
        lease: lease,
        epoch: epoch,
        onResult: onResult,
        onClosed: onClosed,
      );
      if (opened) {
        _announceLease(lease, onLease);
        VoiceTelemetry.mark('STT socket rotated (deepgram)');
        return true;
      }
      // The rotation's fresh lease died with the failed connect: settle it
      // before the takeover mint reads the same daily pool.
      await _abandonLease(lease);
      if (!fallbackBlocked) {
        final assemblyLease = await _fetchAssemblyToken(mode: _activeMode);
        if (assemblyLease != null && recorder != null) {
          final started = await _startAssemblyAi(
            recorder: recorder,
            token: assemblyLease.token,
            model: assemblyLease.model ?? 'universal-3-5-pro',
            sessionId: assemblyLease.sessionId,
            epoch: epoch,
            onResult: onResult,
            onClosed: onClosed,
          );
          if (started) {
            _announceLease(assemblyLease, onLease);
            VoiceTelemetry.mark('STT socket rotated (assemblyai)');
            return true;
          }
          await _abandonLease(assemblyLease);
        }
      }
    }

    // No socket could replace the outgoing one; the caller falls back to a
    // full engine restart (which also settles the surviving capture).
    _fail("ROTATE_FAILED", "socket rotation could not mint/open");
    return false;
  }

  /// Publishes a mint response to the caller's lease callback.
  void _announceLease(
    _SpeechLease lease,
    void Function(SttLease lease)? onLease,
  ) {
    onLease?.call(
      SttLease(
        provider: lease.provider,
        sessionId: lease.sessionId,
        allowanceVoiceSeconds: lease.allowanceVoiceSeconds,
        remainingVoiceSeconds: lease.remainingVoiceSeconds,
        reservedVoiceSeconds: lease.reservedVoiceSeconds,
        model: lease.model,
        routeId: lease.routeId,
      ),
    );
  }
}
