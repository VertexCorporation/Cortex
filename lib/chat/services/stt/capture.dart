part of '../stt_remote.dart';

extension _MicrophoneCapture on RemoteSttService {
  /// ── Capture-path watchdog & recovery ──
  ///
  /// Socket liveness is NOT capture health: the real-device failure had a
  /// perfectly alive socket with a microphone that had been paused by audio
  /// focus — KeepAlive kept the connection open while no frame could ever
  /// arrive. The watchdog samples the frames themselves and, when they
  /// stall, recovers the AUDIO CAPTURE path (a fresh recorder on the same
  /// epoch), leaving the socket alone when it is still open.

  /// On Android, picks the built-in microphone so record_android does not run
  /// its 8 kHz default-device probe before opening the real 16 kHz stream.
  /// On iOS, leaves input selection to AVAudioSession so connected headset
  /// microphones and the active system route are preserved.
  Future<InputDevice?> _resolveInputDevice(AudioRecorder recorder) async {
    if (!Platform.isAndroid) return null;

    try {
      final devices = await recorder.listInputDevices();
      for (final device in devices) {
        if (device.type == InputDeviceType.builtIn) return device;
      }
      return devices.isEmpty ? null : devices.first;
    } catch (e) {
      debugPrint("[RemoteStt] Input device list failed");
      return null;
    }
  }

  /// Mirrors the recorder's own state stream into the health line. A PAUSE
  /// while a session is live is the exact signature of an external capture
  /// stop (the audio-focus bug), and is treated as a stall to recover from.
  void _listenToRecorderState(AudioRecorder recorder, {required int epoch}) {
    _recorderStateSub?.cancel();
    _recorderStateSub = null;
    try {
      _recorderStateSub = recorder.onStateChanged().listen(
        (state) {
          _recorderState = state.name;
          if (epoch != _epoch || _closing) return;
          if (state == RecordState.record) return;
          debugPrint("[RemoteStt] Recorder state -> ${state.name}");
          if (state == RecordState.pause) {
            unawaited(_recoverCapture(epoch, reason: 'recorder paused'));
          }
        },
        onError: (Object e) {
          debugPrint("[RemoteStt] Recorder state stream error");
        },
      );
    } catch (e) {
      // Some platform builds do not expose a state stream; the frame watchdog
      // below still covers the failure mode.
      debugPrint("[RemoteStt] Recorder state stream unavailable");
    }
  }

  void _startCaptureWatchdog(int epoch) {
    _stopCaptureWatchdog();
    _captureWatchdog = Timer.periodic(RemoteSttService._watchdogTick, (_) {
      if (epoch != _epoch) {
        _stopCaptureWatchdog();
        return;
      }
      if (_closing || _recoveringCapture) return;
      if (!isMicLive) return; // Nothing to guard: no capture claims to exist.
      if (!RemoteSttService.captureStalled(
        lastMicFrameAt: _lastMicFrameAt,
        micOpenedAt: _micOpenedAt,
        now: DateTime.now(),
      )) {
        return;
      }
      final stallMs = DateTime.now()
          .difference(_lastMicFrameAt ?? _micOpenedAt ?? DateTime.now())
          .inMilliseconds;
      debugPrint(
        "[RemoteStt] MIC STALLED: no frame for ${stallMs}ms while "
        "listening. Recovering capture path (socket untouched).",
      );
      _fail("MIC_STALLED", "no frame for ${stallMs}ms");
      unawaited(_recoverCapture(epoch, reason: 'frames stalled'));
    });
  }

  void _stopCaptureWatchdog() {
    _captureWatchdog?.cancel();
    _captureWatchdog = null;
  }

  /// Rebuilds the capture path in place: the old recorder (and only it) is
  /// torn down, a fresh one opens on the SAME epoch, and any socket that is
  /// still open keeps running — chunks buffer in [_pending] while the
  /// microphone reopens and are flushed by the first live frame. Exactly one
  /// recorder and one subscription exist at any moment; [_recoveringCapture]
  /// makes overlapping recoveries impossible.
  ///
  /// When even the fresh recorder cannot produce audio, the capture is
  /// genuinely dead: the session's close callback fires with a reconnectable
  /// class so the caller falls back to its full engine restart.
  Future<void> _recoverCapture(int epoch, {required String reason}) async {
    if (_recoveringCapture || epoch != _epoch || _closing) return;
    _recoveringCapture = true;
    try {
      debugPrint("[RemoteStt] Recovering microphone capture ($reason).");
      final oldRecorder = _recorder;

      await _micSubscription?.cancel();
      _micSubscription = null;
      await _recorderStateSub?.cancel();
      _recorderStateSub = null;
      _firstChunk = null;
      _lastMicFrameAt = null;

      try {
        await oldRecorder?.stop();
      } catch (_) {}
      try {
        await oldRecorder?.dispose();
      } catch (_) {}
      _recorder = null;

      // A lifecycle change raced the recovery: the newer session owns the
      // microphone now — nothing left to do here.
      if (epoch != _epoch) return;

      final recorder = AudioRecorder();
      _recorder = recorder;
      final opened = await _openMicrophone(
        recorder,
        epoch: epoch,
        onClosed: _activeOnClosed,
      );
      if (epoch != _epoch) {
        // Superseded mid-recovery: the new session's start path will have
        // stopped this recorder through the epoch check above — it never
        // became ours.
        return;
      }
      if (opened) {
        debugPrint("[RemoteStt] Capture recovered on same epoch.");
        VoiceTelemetry.mark('mic capture recovered');
        return;
      }

      // The microphone cannot be reopened at all: report a reconnectable
      // capture death so the voice layer's full restart takes over.
      await _recorder?.dispose();
      _recorder = null;
      _fail("MIC_RECOVERY_FAILED", reason);
      _activeOnClosed?.call(
        SttCloseInfo(
          provider: _provider ?? 'deepgram',
          closeClass: SttCloseClass.reconnect,
          closeReason: 'microphone recovery failed: $reason',
        ),
      );
    } finally {
      _recoveringCapture = false;
    }
  }

  /// Starts recording and waits for the device to prove it by handing over a
  /// buffer.
  ///
  /// `echoCancel` and `noiseSuppress` make record_android ask for the
  /// VOICE_COMMUNICATION audio source instead of the plain microphone. On some
  /// hardware that source starts without complaint and then stays silent
  /// forever — `startStream` succeeds, `isRecording` reports true, and not one
  /// buffer ever arrives. Waiting for real audio is the only way to catch it,
  /// since nothing throws.
  ///
  /// The second attempt gives up the effects. Worse audio for Deepgram to work
  /// with beats no audio at all.
  Future<bool> _openMicrophone(
    AudioRecorder recorder, {
    required int epoch,
    void Function(SttCloseInfo info)? onClosed,
  }) async {
    if (IosVoiceAudioSession.isSupported) {
      try {
        await recorder.ios?.manageAudioSession(false);
        await IosVoiceAudioSession.activate();
      } catch (error) {
        _fail('IOS_AUDIO_SESSION_FAILED', error);
        return false;
      }
    }
    // The capture is configured with three deliberate additions, all born on
    // a real-device failure:
    //
    //  * `device` — record_android otherwise probes the default input device
    //    by opening a THROWAWAY 8 kHz AudioRecord, starting it, reading the
    //    routed device, and releasing it — only then opening the real 16 kHz
    //    stream. That double microphone open doubled capture setup and made
    //    voice startup visibly slow. Passing the built-in microphone
    //    explicitly skips the probe: the pipeline opens directly at 16 kHz.
    //
    //  * `AudioInterruptionMode.none` — by default record_android requests
    //    audio focus for the microphone and PAUSES the recording forever on
    //    any focus loss (resume only exists in pauseResume mode). Our own
    //    TTS player used to request per-sentence focus, so the second
    //    sentence's playback silently killed the microphone — the socket
    //    stayed alive, KeepAlive frames flowed, and the user's next words
    //    never reached the server. Voice Mode needs the mic immune to focus
    //    churn; the watchdog below recovers the capture if anything else
    //    ever stops it. AEC/NS stay enabled in the withEffects config.
    //
    //  * `androidConfig` — the VOICE_COMMUNICATION audio source plus
    //    AudioManagerMode.modeInCommunication put the capture in the same
    //    audio domain Voice Mode's playback now runs in (see
    //    RemoteTtsService's audio context), which is the configuration Android
    //    needs to reference-cancel the app's own speaker output inside the
    //    mic signal. Without it the HAL AEC has no reference for our playback
    //    and the assistant's spoken words transcribed back as user speech.
    //    The microphone itself keeps all the guarantees above: it is never
    //    paused, muted or re-opened by this, and AEC/NS stay on. The `plain`
    //    fallback keeps the stock config so a device that rejects the
    //    communication routing still gets a working capture.
    final prepared = _builtIn;
    _builtIn = null;
    final InputDevice? device = prepared ?? await _resolveInputDevice(recorder);
    if (epoch != _epoch) return false;
    final withEffects = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: RemoteSttService._sampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
      device: device,
      audioInterruption: AudioInterruptionMode.none,
      androidConfig: const AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceCommunication,
        audioManagerMode: AudioManagerMode.modeInCommunication,
      ),
    );
    final plain = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: RemoteSttService._sampleRate,
      numChannels: 1,
      device: prepared == null ? device : null,
      audioInterruption: AudioInterruptionMode.none,
    );

    for (final attempt in [
      (config: withEffects, label: "with_effects"),
      (config: plain, label: "plain"),
    ]) {
      final Stream<Uint8List> stream;
      try {
        VoiceTelemetry.mark('STT recorder start ($attempt.label)');
        stream = await recorder.startStream(attempt.config);
      } catch (e) {
        _fail("MIC_START_FAILED_${attempt.label}", e);
        continue;
      }

      _firstChunk = Completer<void>();
      _micOpenedAt = DateTime.now();
      _lastMicFrameAt = null;
      _listenToRecorderState(recorder, epoch: epoch);
      _micSubscription = stream.listen(
        (chunk) {
          // A microphone owned by a superseded session must not feed a
          // successor's socket.
          if (epoch != _epoch || _closing || chunk.length < 2) return;
          // Frame RECEIVED from the recorder — independent of the socket, so
          // the watchdog can tell a dead capture from a dead socket.
          _lastMicFrameAt = DateTime.now();
          if (!(_firstChunk?.isCompleted ?? true)) {
            _firstChunk!.complete();
            VoiceTelemetry.mark('mic frames flowing (${attempt.label})');
          }
          _chunksSent++;
          soundLevel.value = pcmLevelOf(chunk);
          final chunkPeak = pcmPeakOf(chunk);
          if (chunkPeak > _peakSinceHealth) _peakSinceHealth = chunkPeak;

          final socket = _socket;
          if (socket != null && socket.readyState == WebSocket.open) {
            _sendPcmChunk(socket, chunk);
            if (!_pcmForwarded) {
              _pcmForwarded = true;
              VoiceTelemetry.mark('first PCM forwarded to socket');
            }
            // Active streaming: mark the line as flowing so the keep-alive
            // tick stays suppressed while audio frames move.
            _lastAudioSentAt = DateTime.now();
          } else {
            _pending.add(chunk);
          }
        },
        onError: (Object e) {
          _fail("MIC_ERROR", e);
          unawaited(stop());
          // The microphone itself died: no socket close to classify, but
          // the capture is gone, so the caller's reconnect path must fall
          // back to a full engine restart.
          onClosed?.call(
            SttCloseInfo(
              provider: _provider ?? 'deepgram',
              closeClass: SttCloseClass.reconnect,
            ),
          );
        },
        cancelOnError: true,
      );

      var gotAudio = true;
      try {
        await _firstChunk!.future.timeout(RemoteSttService._audioProbe);
      } on TimeoutException {
        gotAudio = false;
      }

      if (_closing || epoch != _epoch) return false;
      if (gotAudio) return true;

      var recording = false;
      try {
        recording = await recorder.isRecording();
      } catch (_) {}
      _fail(
        "NO_AUDIO_${attempt.label}",
        "isRecording=$recording after ${RemoteSttService._audioProbe.inMilliseconds}ms",
      );

      await _micSubscription?.cancel();
      _micSubscription = null;
      await _recorderStateSub?.cancel();
      _recorderStateSub = null;
      _pending.clear();
      try {
        await recorder.stop();
      } catch (_) {}
    }

    return false;
  }

  // Flush even if the user has already paused and no new frame arrives.
  void _flushPendingPcm(int epoch) {
    final socket = _socket;
    if (_closing || epoch != _epoch || socket == null ||
        socket.readyState != WebSocket.open) {
      return;
    }
    final count = _pending.flush((chunk) => _sendPcmChunk(socket, chunk));
    if (count == 0) return;
    _lastAudioSentAt = DateTime.now();
    _pcmForwarded = true;
    VoiceTelemetry.mark('first PCM forwarded to socket ($count buffered)');
  }

  void _sendPcmChunk(WebSocket socket, Uint8List chunk) {
    if (_provider == 'elevenlabs') {
      socket.add(
        jsonEncode({
          'message_type': 'input_audio_chunk',
          'audio_base_64': base64Encode(chunk),
          'commit': false,
        }),
      );
    } else {
      socket.add(chunk);
    }
  }
}
