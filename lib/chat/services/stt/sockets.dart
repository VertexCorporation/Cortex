part of '../stt_remote.dart';

extension _ProviderSockets on RemoteSttService {
  Future<bool> _startAssemblyAi({
    required AudioRecorder recorder,
    required String token,
    String model = 'universal-3-5-pro',
    required int epoch,
    String? sessionId,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
  }) async {
    // Every socket open retires the previous socket's handlers (see
    // [_socketGen]); rotation relies on this to close a live socket without
    // its close event being misread as an unexpected death.
    final socketGen = ++_socketGen;
    try {
      // Temporary tokens must be redeemed via the `token` query parameter —
      // the documented interface for one-time streaming tokens — and the
      // speech_model must mirror the label/rate Fulcrum books usage under
      // ("universal-3-5-pro"). Uri.replace encodes the token safely.
      final assemblyUrl = Uri.parse('wss://streaming.assemblyai.com/v3/ws')
          .replace(
            queryParameters: {
              'sample_rate': '${RemoteSttService._sampleRate}',
              'speech_model': model,
              'token': token,
            },
          );
      VoiceTelemetry.mark('STT socket connect start (assemblyai)');
      _socket = await WebSocket.connect(assemblyUrl.toString())
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint("[RemoteStt] AssemblyAI connect failed");
      _socket = null;
      return false;
    }

    _recorder = recorder;
    _provider = 'assemblyai';
    _sessionId = sessionId;
    _sessionStartedAt = DateTime.now();
    _lastErrorMsgCode = null;
    _pcmForwarded = false;
    _socket!.listen(
      (dynamic message) {
        if (epoch != _epoch || socketGen != _socketGen) return;
        if (message is! String) return;
        _captureAssemblyUsage(message);
        final result = SpeechTranscripts.parseAssemblyTranscript(message);
        if (result != null) onResult(result);
      },
      onError: (Object e) {
        if (epoch != _epoch || socketGen != _socketGen) return;
        debugPrint("[RemoteStt] AssemblyAI socket error");
        final socket = _socket;
        _handleUnexpectedSocketDeath(
          epoch,
          SttCloseInfo(
            provider: 'assemblyai',
            closeCode: socket?.closeCode,
            closeReason: socket?.closeReason,
            closeClass: SttCloseInfo.classify(
              provider: 'assemblyai',
              closeCode: socket?.closeCode,
              closeReason: socket?.closeReason,
              msgCode: _lastErrorMsgCode,
            ),
          ),
          onClosed,
        );
      },
      onDone: () {
        if (epoch != _epoch || socketGen != _socketGen) return;
        if (!_closing) {
          final socket = _socket;
          final info = SttCloseInfo(
            provider: 'assemblyai',
            closeCode: socket?.closeCode,
            closeReason: socket?.closeReason,
            closeClass: SttCloseInfo.classify(
              provider: 'assemblyai',
              closeCode: socket?.closeCode,
              closeReason: socket?.closeReason,
              msgCode: _lastErrorMsgCode,
            ),
          );
          _fail(
            "SOCKET_CLOSED",
            "code=${socket?.closeCode} reason=${socket?.closeReason}",
          );
          _handleUnexpectedSocketDeath(epoch, info, onClosed);
          return;
        }
        unawaited(stop());
      },
      cancelOnError: true,
    );

    // The microphone is already streaming from _openMicrophone: its
    // subscription reads _socket on every chunk, so the live audio (and
    // anything buffered in _pending while the socket was opening) flows to
    // AssemblyAI from here on without restarting the recorder.
    _startCaptureWatchdog(epoch);
    _flushPendingPcm(epoch);
    VoiceTelemetry.mark('STT socket open (assemblyai)');
    return true;
  }

  Future<bool> _startElevenLabs({
    required AudioRecorder recorder,
    required String token,
    required String model,
    required int epoch,
    String? sessionId,
    String? language,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
  }) async {
    final socketGen = ++_socketGen;
    try {
      final query = <String, String>{
        'model_id': model,
        'token': token,
        'audio_format': 'pcm_16000',
        ...RemoteSttService.elevenTurnSettings,
      };
      if (language != null && language.isNotEmpty) {
        query['language_code'] = language;
      }
      final url = Uri.parse(
        'wss://api.elevenlabs.io/v1/speech-to-text/realtime',
      ).replace(queryParameters: query);
      VoiceTelemetry.mark('STT socket connect start (elevenlabs)');
      _socket = await WebSocket.connect(url.toString())
          .timeout(const Duration(seconds: 10));
    } catch (error) {
      _fail('ELEVENLABS_CONNECT_FAILED', error);
      _socket = null;
      return false;
    }
    _recorder = recorder;
    _provider = 'elevenlabs';
    _sessionId = sessionId;
    _sessionStartedAt = DateTime.now();
    _lastErrorMsgCode = null;
    _pcmForwarded = false;
    _socket!.listen(
      (dynamic message) {
        if (epoch != _epoch || socketGen != _socketGen || message is! String) {
          return;
        }
        final result = SpeechTranscripts.parseElevenLabsTranscript(message);
        if (result != null) {
          _transcriptsSeen++;
          onResult(result);
        }
      },
      onError: (Object error) {
        if (epoch != _epoch || socketGen != _socketGen) return;
        _handleUnexpectedSocketDeath(
          epoch,
          SttCloseInfo(
            provider: 'elevenlabs',
            closeCode: _socket?.closeCode,
            closeReason: _socket?.closeReason,
            closeClass: SttCloseInfo.classify(
              provider: 'elevenlabs',
              closeCode: _socket?.closeCode,
              closeReason: _socket?.closeReason,
            ),
          ),
          onClosed,
        );
      },
      onDone: () {
        if (epoch != _epoch || socketGen != _socketGen || _closing) return;
        _handleUnexpectedSocketDeath(
          epoch,
          SttCloseInfo(
            provider: 'elevenlabs',
            closeCode: _socket?.closeCode,
            closeReason: _socket?.closeReason,
            closeClass: SttCloseInfo.classify(
              provider: 'elevenlabs',
              closeCode: _socket?.closeCode,
              closeReason: _socket?.closeReason,
            ),
          ),
          onClosed,
        );
      },
      cancelOnError: true,
    );
    _startCaptureWatchdog(epoch);
    _flushPendingPcm(epoch);
    VoiceTelemetry.mark('STT socket open (elevenlabs)');
    return true;
  }

  /// Opens the Deepgram socket for a freshly minted lease — shared by the
  /// initial start and a socket-only reconnect. Returns false when the
  /// connect fails (the caller decides about the AssemblyAI takeover).
  Future<bool> _openDeepgramSocket({
    required _SpeechLease lease,
    required int epoch,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
  }) async {
    // Retire the previous socket's handlers FIRST: a socket replaced by a
    // rotation or takeover must not be able to report its own close as an
    // unexpected death once a successor exists (see [_socketGen]).
    final socketGen = ++_socketGen;
    try {
      VoiceTelemetry.mark('STT socket connect start (deepgram)');
      final deepgramUrl = Uri.parse('wss://api.deepgram.com/v1/listen').replace(
        queryParameters: {
          'model': lease.model ?? 'nova-3',
          'language': lease.model?.contains('multilingual') == true
              ? 'multi'
              : 'multi',
          'encoding': 'linear16',
          'sample_rate': '${RemoteSttService._sampleRate}',
          'channels': '1',
          'interim_results': 'true',
          'smart_format': 'true',
        },
      );
      _socket = await WebSocket.connect(
        deepgramUrl.toString(),
        headers: {'Authorization': 'Bearer ${lease.token}'},
      ).timeout(const Duration(seconds: 10));
    } catch (e) {
      _fail("CONNECT_FAILED", e);
      _socket = null;
      return false;
    }

    _provider = 'deepgram';
    _sessionId = lease.sessionId;
    _sessionStartedAt = DateTime.now();
    _lastErrorMsgCode = null;
    _pcmForwarded = false;

    _attachDeepgramListeners(
      epoch,
      socketGen: socketGen,
      onResult: onResult,
      onClosed: onClosed,
    );
    _startKeepAlive(epoch);
    _startCaptureWatchdog(epoch);
    _flushPendingPcm(epoch);
    VoiceTelemetry.mark('STT socket open (deepgram)');
    return true;
  }

  /// Wires the Deepgram socket's message/error/done handlers. Every handler
  /// is epoch-guarded, so listeners of a superseded session can never touch
  /// its successor. A close we did not ask for is CLASSIFIED (close code +
  /// close reason + the NET code the last Error message carried) and handed
  /// to [onClosed]; when the microphone is still alive the session is NOT
  /// torn down — the caller reconnects the socket alone and the capture
  /// keeps buffering into [_pending] until it lands.
  void _attachDeepgramListeners(
    int epoch, {
    required int socketGen,
    required void Function(SttResult result) onResult,
    void Function(SttCloseInfo info)? onClosed,
  }) {
    _socket!.listen(
      (dynamic message) {
        if (epoch != _epoch || socketGen != _socketGen) return;
        if (message is! String) return;
        _captureDeepgramUsage(message);
        final result = SpeechTranscripts.parseDeepgramTranscript(
          message,
          onProviderError: (msgCode, detail) {
            if (msgCode != null && msgCode.isNotEmpty) {
              _lastErrorMsgCode = msgCode;
            }
            _fail('DEEPGRAM_ERROR', detail);
          },
        );
        if (result != null) {
          _transcriptsSeen++;
          onResult(result);
        }
      },
      onError: (Object e) {
        if (epoch != _epoch || socketGen != _socketGen) return;
        _fail("SOCKET_ERROR", e);
        final socket = _socket;
        final info = SttCloseInfo(
          provider: 'deepgram',
          closeCode: socket?.closeCode,
          closeReason: socket?.closeReason,
          msgCode: _lastErrorMsgCode,
          closeClass: SttCloseInfo.classify(
            provider: 'deepgram',
            closeCode: socket?.closeCode,
            closeReason: socket?.closeReason,
            msgCode: _lastErrorMsgCode,
          ),
        );
        _handleUnexpectedSocketDeath(epoch, info, onClosed);
      },
      onDone: () {
        if (epoch != _epoch || socketGen != _socketGen) return;
        // A close we did not ask for carries Deepgram's reason for it.
        if (!_closing) {
          final socket = _socket;
          final info = SttCloseInfo(
            provider: 'deepgram',
            closeCode: socket?.closeCode,
            closeReason: socket?.closeReason,
            msgCode: _lastErrorMsgCode,
            closeClass: SttCloseInfo.classify(
              provider: 'deepgram',
              closeCode: socket?.closeCode,
              closeReason: socket?.closeReason,
              msgCode: _lastErrorMsgCode,
            ),
          );
          _fail(
            "SOCKET_CLOSED",
            "code=${socket?.closeCode} "
                "reason=${socket?.closeReason} msg=${info.msgCode}",
          );
          _handleUnexpectedSocketDeath(epoch, info, onClosed);
          return;
        }
        unawaited(stop());
      },
      cancelOnError: true,
    );
  }

  void _captureDeepgramUsage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded['type'] == 'Metadata') {
        final requestId = decoded['request_id'];
        if (requestId is String && requestId.isNotEmpty) {
          _providerRequestId = requestId;
        }
        final duration = num.tryParse('${decoded['duration'] ?? ''}');
        if (duration != null && duration >= 0) {
          _providerDurationSeconds = duration.toDouble();
        }
      }
    } catch (_) {}
  }

  void _captureAssemblyUsage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded['type'] == 'Termination') {
        final audio = num.tryParse(
          '${decoded['audio_duration_seconds'] ?? ''}',
        );
        final session = num.tryParse(
          '${decoded['session_duration_seconds'] ?? ''}',
        );
        if (audio != null && audio >= 0) {
          _providerDurationSeconds = audio.toDouble();
        }
        if (session != null && session >= 0) {
          _providerSessionDurationSeconds = session.toDouble();
        }
      }
    } catch (_) {}
  }
}
