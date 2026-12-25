part of '../stt_remote.dart';

extension _RemoteSttServiceSettlement on RemoteSttService {
  Future<void> _stopInternal() async {
    // Invalidate every listener created by the session being stopped FIRST:
    // a late socket onDone or mic error arriving after this point must find
    // its epoch stale and do nothing.
    ++_epoch;

    // A session that captured audio and got nothing back is the case with no
    // other symptom: the socket behaved, the waveform moved, and the text
    // field stayed empty. Record it before the counters are cleared.
    if (_chunksSent > 0 && _transcriptsSeen == 0 && _socket != null) {
      _fail("NO_TRANSCRIPT", "chunks=$_chunksSent");
      // Sent now rather than waiting to ride along with the next token
      // request: a user who gets nothing back tends not to try again, and
      // that is exactly the session worth hearing about.
      unawaited(_report());
    }
    _chunksSent = 0;
    _transcriptsSeen = 0;

    _closing = true;
    soundLevel.value = 0.0;
    _pending.clear();
    _firstChunk = null;

    // The keep-alive clock, the capture watchdog and the reconnect plumbing
    // die with the capture they belonged to.
    _stopKeepAlive();
    _stopCaptureWatchdog();
    _lastAudioSentAt = null;
    _lastMicFrameAt = null;
    _micOpenedAt = null;
    _lastTranscriptAt = null;
    _recorderState = null;
    _recoveringCapture = false;
    _lastErrorMsgCode = null;
    _pcmForwarded = false;
    _peakSinceHealth = 0.0;
    _activeOnResult = null;
    _activeOnClosed = null;
    _activeOnLease = null;
    _activeMode = null;

    await _micSubscription?.cancel();
    _micSubscription = null;
    await _recorderStateSub?.cancel();
    _recorderStateSub = null;

    try {
      await _recorder?.stop();
    } catch (e) {
      debugPrint("[RemoteStt] Recorder stop failed");
    }
    try {
      await _recorder?.dispose();
    } catch (_) {}
    _recorder = null;

    final socket = _socket;
    final provider = _provider;
    final sessionId = _sessionId;
    final startedAt = _sessionStartedAt;
    _socket = null;
    if (socket != null) {
      try {
        if (socket.readyState == WebSocket.open) {
          if (provider == 'elevenlabs') {
            socket.add(
              jsonEncode({
                'message_type': 'input_audio_chunk',
                'audio_base_64': '',
                'commit': true,
              }),
            );
          } else {
            socket.add(
              jsonEncode({
                'type': provider == 'assemblyai' ? 'Terminate' : 'CloseStream',
              }),
            );
          }
          // Let the provider deliver its final usage metadata before closing.
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
        await socket.close();
      } catch (e) {
        debugPrint("[RemoteStt] Socket close failed");
      }
    }
    await _settleUsage(
      provider: provider,
      sessionId: sessionId,
      fallbackDurationSeconds: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds / 1000.0,
    );
    _provider = null;
    _sessionId = null;
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;
    _sessionStartedAt = null;
  }

  /// Settles one usage session. Returns whether the server accepted the
  /// settlement — callers that must not lose a reservation (a minted lease
  /// whose socket never opened) retry on false; the ordinary end-of-session
  /// path treats a lost report as acceptable noise.
  Future<bool> _settleUsage({
    required String? provider,
    required String? sessionId,
    required double fallbackDurationSeconds,
  }) async {
    if (provider == null || sessionId == null) return false;
    try {
      final user = FirebaseAuth.instance.currentUser;
      final idToken = await user?.getIdToken();
      if (idToken == null) return false;
      final response = await _dio.post<void>(
        RemoteSttService._settleUsageEndpoint,
        data: <String, dynamic>{
          'provider': provider,
          'sessionId': sessionId,
          if (_providerRequestId != null) 'requestId': _providerRequestId,
          'durationSeconds':
              _providerDurationSeconds ?? fallbackDurationSeconds,
          if (_providerSessionDurationSeconds != null)
            'sessionDurationSeconds': _providerSessionDurationSeconds,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[RemoteStt] Usage settlement failed');
      return false;
    }
  }

  /// Settles a minted lease whose socket never opened, releasing its
  /// reserved window (up to VOICE_WINDOW_SECONDS) back into the daily pool
  /// immediately. The settle is AWAITED on every path that is about to mint
  /// another lease from that same pool: a still-standing reservation makes
  /// the pool look exhausted to the server, so without this a failed connect
  /// stacked a fresh 300-second reservation onto the previous one and a few
  /// retries could burn the entire daily allowance with no real session ever
  /// having run (observed live: 720/720 seconds gone, every one stranded).
  ///
  /// A lease without a session id (a server predating the usage contract)
  /// reserved nothing, so there is nothing to release.
  Future<void> _abandonLease(_SpeechLease lease) async {
    final sessionId = lease.sessionId;
    if (sessionId == null) return;

    // An abandoned lease never produced provider usage: clear the trackers
    // so the settle books exactly zero (defense in depth — every caller
    // reaches here with them already null).
    _providerDurationSeconds = null;
    _providerSessionDurationSeconds = null;
    _providerRequestId = null;

    var settled = await _settleUsage(
      provider: lease.provider,
      sessionId: sessionId,
      fallbackDurationSeconds: 0,
    );
    if (!settled) {
      // One retry: whatever killed the connect often kills the first settle
      // too, and the reservation this must release is worth a second
      // attempt before it strands until the daily window rolls over.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      settled = await _settleUsage(
        provider: lease.provider,
        sessionId: sessionId,
        fallbackDurationSeconds: 0,
      );
    }
    VoiceTelemetry.mark(
      settled
          ? 'STT lease abandoned (${lease.provider}) — reservation released'
          : 'STT lease abandoned (${lease.provider}) — settlement failed',
    );
    if (!settled) {
      debugPrint(
        "[RemoteStt] Abandoned ${lease.provider} lease could not be "
        "settled; its reservation strands until the daily window rolls over",
      );
    }
  }
}
