part of '../api.dart';

extension _ApiTransport on ApiService {
  /// Internal request handler.
  Future<String> _getResponse({
    String? turnKey,
    required List<Map<String, dynamic>> messages,
    required String model,
    bool isPremium = false,
    String? source,
    List<Map<String, dynamic>>? tools,
    bool enablefeatureReasoning = false,
    bool enableWebSearch = false,
    bool enableRag = false,
    bool isCharacterModel = false,
    // Generation key (image/video/audio) for the Create Image/Video/Audio
    // features. The client never prepends any prompt text; the server uses
    // this key to skip intent analysis, route directly to the matching
    // model group and prepend the canonical prefix itself.
    String? generationTarget,
    Function(String textChunk)? onTextChunk,
    Function(String featureReasoning)? onfeatureReasoning,
    FutureOr<void> Function(String imageUrl)? onImageReceived,
    FutureOr<void> Function(String videoUrl)? onVideoReceived,
    FutureOr<void> Function(String audioUrl)? onAudioReceived,
    FutureOr<void> Function(String mediaType)? onMediaGenerating,
    Function(List<dynamic> toolCalls)? onToolCall,
    Function(String toolName)? onToolActivity,
    Function(bool truncated)? onStreamDone,
    Function(List<dynamic> citations)? onCitations,
    Function(bool active)? onWebSearchActive,
    Function(String title)? onTitleReceived,
    void Function(String)? onResponseModel,
    Function()? onServerFallback,
    required AppLocalizations localizations,
    // Delegated behavioral metadata – owned by Fulcrum/Synapse, not localized here
    String? customInstruction,
    String? userMemory,
    String? characterRole,
    bool voiceMode = false,
    String? featureMode,
    bool flowMode = false,
    String langCode = 'en',
  }) async {
    _cancelToken = CancelToken();

    // Correlation ID for this generation attempt chain: echoed by the
    // client-side [ChatRequest] log and by the gateway's
    // [REQ_START]/[MEDIA]/[ROUTE_DECISION]/[CREDIT_*] lines, so a production
    // trace can follow one request end-to-end across services.
    final String generationId = const Uuid().v4();

    var candidate = _auth.currentUser;
    if (candidate == null && kDebugMode) {
      // DEBUG-ONLY SELF-HEAL: a lost/failed anonymous session (e.g. the
      // startup login raced a flaky network) should not block debug testing
      // behind the generic sign-in gate. Try once to establish an anonymous
      // session inline; if it cannot be established (web targets without the
      // Firebase console's localhost allowlist still cannot authenticate),
      // the regular gate below fires exactly as in release builds.
      try {
        final credential = await FirebaseAuth.instance
            .signInAnonymously()
            .timeout(const Duration(seconds: 8));
        candidate = credential.user;
        debugPrint(
            '[ApiService] Debug anonymous session established');
      } catch (e) {
        debugPrint('[ApiService] Debug anonymous sign-in failed');
      }
    }
    if (candidate == null) {
      throw ApiException(localizations.errorUserNotAuthenticated,
          statusCode: 401, code: 'NO_USER');
    }
    final user = candidate;

    void ensureCurrentUser() {
      if (_auth.currentUser?.uid != user.uid) {
        throw ApiException(localizations.errorUserNotAuthenticated,
            statusCode: 401, code: 'USER_CHANGED');
      }
    }

    Future<String> requestToken({bool forceRefresh = false}) async {
      ensureCurrentUser();
      // Firebase owns token caching and expiry; never share a token across users.
      final token = await user.getIdToken(forceRefresh);
      ensureCurrentUser();
      if (token == null || token.isEmpty) {
        throw ApiException(localizations.errorUserNotAuthenticated,
            statusCode: 401, code: 'NO_TOKEN');
      }
      return token;
    }

    // Fulcrum rejects App Check before auth, billing or generation. Dio
    // preserves the error body as a stream for SSE requests.
    Future<bool> appCheckRejected(Object? data) async {
      try {
        if (data is ResponseBody) {
          final bytes = await data.stream
              .expand<int>((chunk) => chunk)
              .take(1025)
              .toList()
              .timeout(const Duration(seconds: 3));
          if (bytes.length > 1024) return false;
          data = utf8.decode(bytes);
        }
        if (data is String) data = jsonDecode(data);
        return data is Map && data['error'] == 'APP_CHECK_REQUIRED';
      } catch (_) {
        return false;
      }
    }

    Future<String> attemptRequest(String token, String targetModel,
        {String? appCheck}) async {
      ensureCurrentUser();
      final completer = Completer<String>();
      final offered = {
        for (final tool in tools ?? const <Map<String, dynamic>>[])
          tool['function']?['name'],
      };

      try {
        debugPrint("[ApiService] Sending request. Model: $targetModel");

        // PAYLOAD-LEVEL attachment accounting: counts the media blocks that
        // are actually serialized into the request body. Unlike the composer's
        // MediaTrace (which reflects provider-side attachment classification),
        // this line is authoritative for "did the attachment reach the wire?"
        // and correlates with the server's [MEDIA] line via GenID.
        int payloadImages = 0, payloadVideos = 0, payloadAudios = 0;
        for (final msg in messages) {
          final content = msg['content'];
          if (content is List) {
            for (final block in content) {
              if (block is Map) {
                final type = block['type'];
                if (type == 'image_url') {
                  payloadImages++;
                } else if (type == 'video_url') {
                  payloadVideos++;
                } else if (type == 'input_audio' || type == 'audio_url') {
                  payloadAudios++;
                }
              }
            }
          }
        }
        debugPrint(
            "[ChatRequest] GenID: $generationId | Model: $targetModel | Attachments: image=$payloadImages video=$payloadVideos audio=$payloadAudios | Messages: ${messages.length} | Stream: true");

        // Set up options with connection reuse.
        // Web: `Cache-Control`/`Connection` are dropped because the browser
        // cannot send `Connection` at all and `Cache-Control` was not in the
        // gateway's CORS preflight allow list — including them rejected the
        // preflight and every chat request failed before reaching the server.
        final options = Options(
          responseType: ResponseType.stream,
          extra: {
            'requireChatAttestation': true,
            'fulcrumSameAccount': () => _auth.currentUser?.uid == user.uid,
            if (appCheck != null) 'fulcrumRenewedAppCheck': appCheck,
          },
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json; charset=UTF-8',
            'Accept': 'text/event-stream',
            if (!kIsWeb) 'Cache-Control': 'no-cache',
            if (!kIsWeb) 'Connection': 'keep-alive', // Connection persistence
          },
          sendTimeout: const Duration(seconds: 30),
        );

        final response = await _dio.post<ResponseBody>(
          _proxyBaseUrl,
          data: jsonEncode({
            "generationId": generationId,
            "turnKey": ?turnKey,
            "generateTitle": onTitleReceived != null,
            "model": targetModel,
            "messages": messages,
            "stream": true,
            "source": ?source,
            "tools": ?tools,
            if (tools != null) "tool_choice": "auto",
            "enableReasoning": enablefeatureReasoning,
            "enableWebSearch": enableWebSearch,
            "isCharacterModel": isCharacterModel,
            "generationTarget": ?generationTarget,
            if (customInstruction != null && customInstruction.isNotEmpty)
              "customInstruction": customInstruction,
            if (userMemory != null && userMemory.isNotEmpty)
              "userMemory": userMemory,
            if (characterRole != null && characterRole.isNotEmpty)
              "characterRole": characterRole,
            "voiceMode": voiceMode,
            if (featureMode != null && featureMode.isNotEmpty)
              "featureMode": featureMode,
            "flowMode": flowMode,
            "langCode": langCode,
            "utcOffsetMinutes": DateTime.now().timeZoneOffset.inMinutes,
          }),
          cancelToken: _cancelToken,
          options: options,
        );

        final stream = response.data?.stream;
        if (stream == null) {
          throw ApiException(localizations.errorServer, code: 'NULL_STREAM');
        }

        _listenForResponse(
          stream,
          completer: completer,
          offered: offered,
          localizations: localizations,
          generationId: generationId,
          onTextChunk: onTextChunk,
          onfeatureReasoning: onfeatureReasoning,
          onImageReceived: onImageReceived,
          onVideoReceived: onVideoReceived,
          onAudioReceived: onAudioReceived,
          onMediaGenerating: onMediaGenerating,
          onToolCall: onToolCall,
          onToolActivity: onToolActivity,
          onStreamDone: onStreamDone,
          onCitations: onCitations,
          onWebSearchActive: onWebSearchActive,
          onTitleReceived: onTitleReceived,
          onResponseModel: onResponseModel,
          onServerFallback: onServerFallback,
        );

        return await completer.future;
      } on DioException {
        rethrow;
      }
    }

    // Fulcrum owns provider failover. Replaying a streamed or billable
    // request against a cached model can duplicate work or lose its inputs.
    try {
      var token = await requestToken();
      String? appCheck;
      var refreshedAuth = false;
      while (true) {
        try {
          return await attemptRequest(token, model, appCheck: appCheck);
        } on DioException catch (e) {
          if (e.response?.statusCode != 401) rethrow;
          ensureCurrentUser();
          if (await appCheckRejected(e.response?.data)) {
            reportRejectedChatAttestation();
            if (!kIsWeb && appCheck == null) {
              ensureCurrentUser();
              for (final interceptor in _dio.interceptors) {
                if (interceptor is FulcrumAppCheckInterceptor) {
                  appCheck = await interceptor.refresh();
                  break;
                }
              }
              ensureCurrentUser();
              if (appCheck != null && appCheck.isNotEmpty) continue;
            }
            throw ApiException(localizations.errorServer,
                statusCode: 401, code: 'APP_CHECK_REQUIRED');
          }
          if (refreshedAuth) rethrow;
          refreshedAuth = true;
          token = await requestToken(forceRefresh: true);
        }
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) throw UserCancelledException();
      if (e.error is ChatAccountChanged) {
        throw ApiException(localizations.errorUserNotAuthenticated, code: 'USER_CHANGED');
      }
      if (e.error is ChatAttestationMissing) {
        throw ApiException(localizations.errorServer, code: 'APP_CHECK_REQUIRED');
      }
      final status = e.response?.statusCode;
      final (message, code) = switch (status) {
        401 => (localizations.errorUserNotAuthenticated, 'TOKEN_INVALID'),
        403 => (localizations.requestFailed, 'PERMISSION_DENIED'),
        413 => (localizations.chatAttachmentsTooLarge, 'ATTACHMENT_TOO_LARGE'),
        408 || 504 => (localizations.pluginsTimeout, 'TIMEOUT'),
        502 => (localizations.chatServiceBusy, 'PROVIDER_UNAVAILABLE'),
        503 => (localizations.chatServiceBusy, 'HTTP_503'),
        null when e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout => (localizations.pluginsTimeout, 'TIMEOUT'),
        429 => (localizations.chatServiceBusy, 'RATE_LIMITED'),
        400 || 422 => (localizations.requestFailed, 'INVALID_ARGUMENT'),
        null => (localizations.errorNetwork, 'CONNECTION_ERROR'),
        _ => (localizations.errorServer, 'HTTP_$status'),
      };
      debugPrint('[ChatRequest] GenID: $generationId | Failure: $code');
      throw ApiException(message, statusCode: status, code: code);
    } catch (e, stack) {
      if (e is UserCancelledException || e is ApiException) rethrow;
      if (kDebugMode) debugPrintStack(label: 'Chat failure: ${e.runtimeType}', stackTrace: stack);
      throw ApiException(localizations.errorServer, code: 'UNEXPECTED_ERROR');
    } finally {
      _cancelToken = null;
    }
  }
}
