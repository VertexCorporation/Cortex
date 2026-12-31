part of '../offline.dart';

extension _OfflineServiceEvents on OfflineService {
  /// Tears down any native generation that is still decoding so the NEXT
  /// conversation's generation can own the channel exclusively.
  ///
  /// Stops the stale stream and waits (bounded) for its terminal
  /// `onMessageComplete` ack. While tearing down, the event gate is closed:
  /// the stale stream's remaining tokens are dropped and its completion is
  /// never forwarded to [ResponseService] — otherwise the abandoned
  /// conversation's completion would finalize the message of the NEW
  /// conversation that is about to start waiting.
  Future<void> _teardownStaleNativeStream(String reason) async {
    _nativeJourney?.finish('response_cancelled');
    _nativeJourney = null;
    // Close the gate FIRST: from this instant, no native event of the
    // previous generation may reach the conversation provider.
    _acceptingNativeEvents = false;

    if (!_isNativeStreamActive) {
      // No live native stream (idle, or the previous generation already
      // completed normally) — nothing to stop or wait for.
      return;
    }

    final Completer<void> ack = Completer<void>();
    _staleStreamTeardown = ack;
    debugPrint('[OfflineService] Tearing down stale native stream before $reason.');

    try {
      await OfflineService._llamaChannel.invokeMethod('stopGeneration');
    } catch (e) {
      debugPrint('[OfflineService] stopGeneration during teardown failed: $e');
    }

    try {
      await ack.future.timeout(const Duration(seconds: 2));
      debugPrint('[OfflineService] Stale stream acknowledged stop.');
    } on TimeoutException {
      debugPrint(
          '[OfflineService] WARNING: stale stream did not acknowledge stop within 2s; proceeding with the new generation anyway.');
    }

    _staleStreamTeardown = null;
    _isNativeStreamActive = false;
  }

  Future<void> _requestNativeStopForControlToken() async {
    try {
      await OfflineService._llamaChannel.invokeMethod('stopGeneration');
    } catch (e) {
      debugPrint(
          "[OfflineService] Native stop after model control token failed: $e");
    }
  }

  Future<void> _eventsStopGeneration() async {
    _nativeJourney?.finish('response_cancelled');
    _nativeJourney = null;
    debugPrint("[OfflineService] Invoking 'stopGeneration'.");
    _retryTimer?.cancel();
    _isLaunchingNativeStream = false;
    _launchBufferedTokens.clear();
    _launchBufferedCompletion = false;
    // The app is abandoning the current generation (stop button, chat
    // switch, or the SendService pre-kill that precedes a new exchange).
    // Close the event gate IMMEDIATELY: the dying stream's remaining tokens
    // — and its terminal completion — must never be routed into a
    // conversation that starts waiting afterwards (the cross-conversation
    // leak). The gate reopens only when the next generation is accepted.
    _acceptingNativeEvents = false;
    await OfflineService._llamaChannel.invokeMethod('stopGeneration');
  }

  Future<void> _retryDelay(Duration duration) {
    final completer = Completer<void>();
    _retryTimer = Timer(duration, () => completer.complete());
    return completer.future;
  }

  void _handleAcceptedNativeToken(String rawToken) {
    if (_forceAbortCurrentStream || rawToken.isEmpty) return;

    final processor = _currentProcessor;
    if (processor == null) {
      if (_shouldAbortForRepetition(rawToken)) {
        _handleRepetitionAbort();
      } else if (_isOutputCompromised(rawToken)) {
        _didEmitVisibleOutput = true;
        _handleFirewallOutputAbort();
      } else {
        _didEmitVisibleOutput = true;
        if (rawToken.trim().isNotEmpty) _nativeJourney?.chunk();
        _responseService.onMessageResponse(rawToken);
      }
      return;
    }

    final String? processedToken = processor.processToken(rawToken);
    if (processedToken == null || processedToken.isEmpty) return;
    if (_shouldAbortForRepetition(processedToken)) {
      _handleRepetitionAbort();
      return;
    }
    if (_isOutputCompromised(processedToken)) {
      _didEmitVisibleOutput = true;
      _handleFirewallOutputAbort();
      return;
    }

    _didEmitVisibleOutput = true;
    if (processedToken.trim().isNotEmpty) _nativeJourney?.chunk();
    _responseService.onMessageResponse(processedToken);
  }

  Future<void> _handleAcceptedNativeCompletion() async {
    _isNativeStreamActive = false;
    _acceptingNativeEvents = false;
    debugPrint("[OfflineService] Complete.");

    final tail = _currentProcessor?.finalize();
    if (tail != null && tail.isNotEmpty) {
      _didEmitVisibleOutput = true;
      if (tail.trim().isNotEmpty) _nativeJourney?.chunk();
      _responseService.onMessageResponse(tail);
    }

    _responseService.finalizeResponse(
      emptyResponseError: _didEmitVisibleOutput ? null : _emptyResponseError,
    );
    final trace = _nativeJourney;
    _nativeJourney = null;
    if (_forceAbortCurrentStream) {
      trace?.finish('response_incomplete');
    } else if (trace?.started == true) {
      trace?.finish('successful_answer');
    } else {
      trace?.finish('response_failed', 'empty');
    }
    _currentProcessor = null;
    _emptyResponseError = null;
    _didEmitVisibleOutput = false;
  }

  Future<void> _eventsMethodCallHandler(MethodCall call) async {
    switch (call.method) {
      case 'onMessageResponse':
        final String rawToken = call.arguments as String? ?? '';
        if (rawToken.isEmpty) return;
        if (!_acceptingNativeEvents && _isLaunchingNativeStream) {
          _launchBufferedTokens.add(rawToken);
          debugPrint(
              '[OfflineService] Buffered token that arrived during native launch (len=${rawToken.length}).');
          return;
        }
        if (!_acceptingNativeEvents) {
          // Token from a generation that was torn down (or never accepted):
          // it belongs to a conversation that is no longer waiting — most
          // commonly one the user left while it was still decoding.
          debugPrint(
              '[OfflineService] Dropped native token from a previous conversation (len=${rawToken.length}).');
          return;
        }
        _handleAcceptedNativeToken(rawToken);
        break;

      case 'onMessageComplete':
        if (!_acceptingNativeEvents && _isLaunchingNativeStream) {
          _launchBufferedCompletion = true;
          debugPrint(
              '[OfflineService] Buffered completion that arrived during native launch.');
          return;
        }
        _isNativeStreamActive = false;
        if (!_acceptingNativeEvents) {
          // Terminal ack of a torn-down / unaccepted generation. Swallowing
          // it prevents the ABANDONED conversation's completion from
          // finalizing the thinking message of the conversation that is
          // currently waiting (which would otherwise lock in its mixed or
          // empty text and drop the real response).
          final Completer<void>? pendingAck = _staleStreamTeardown;
          if (pendingAck != null && !pendingAck.isCompleted) {
            pendingAck.complete();
          }
          debugPrint(
              '[OfflineService] Suppressed stale stream completion (previous conversation); nothing finalized.');
          return;
        }
        await _handleAcceptedNativeCompletion();
        break;

      case 'onModelLoaded':
        debugPrint("[OfflineService] Model Loaded Successfully.");
        _sessionProvider.setLocalModelLoaded(true);
        if (_singleLoadAttemptCompleter != null &&
            !_singleLoadAttemptCompleter!.isCompleted) {
          _singleLoadAttemptCompleter!.complete(true);
        }
        break;

      case 'onModelLoadFailed':
        // The native side sends {"code": ..., "message": ...}; older builds
        // sent a bare message string. Classify so the retry loop and the
        // uninstall policy can act on the true cause.
        String errorCode = 'LOAD_FAILED';
        String errorMessage = 'Unknown error';
        final args = call.arguments;
        if (args is Map) {
          errorCode = args['code'] as String? ?? 'LOAD_FAILED';
          errorMessage = args['message'] as String? ?? 'Unknown error';
        } else if (args is String) {
          errorMessage = args;
        }
        _lastLoadFailureKind = errorCode == 'FILE_NOT_FOUND'
            ? _LoadFailureKind.fileNotFound
            : _LoadFailureKind.engineLoad;
        debugPrint(
            "[OfflineService] Load Failed (code: $errorCode): $errorMessage");
        _sessionProvider.setLocalModelLoaded(false);
        if (_singleLoadAttemptCompleter != null &&
            !_singleLoadAttemptCompleter!.isCompleted) {
          _singleLoadAttemptCompleter!.complete(false);
        }
        break;

      default:
        break;
    }
  }
}
