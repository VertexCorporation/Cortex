// lib/chat/services/api.dart

import 'dart:convert';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/chat/services/tools.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/credits.dart' show formatRenewalRemaining;
import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

class UserCancelledException implements Exception {
  final String message = "Request was cancelled by the user.";

  @override
  String toString() => message;
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class ApiService {
  final String _proxyBaseUrl = "https://sendmessage-o5h7dmtija-ew.a.run.app";
  final String _titleBaseUrl =
      "https://generatefasttitle-o5h7dmtija-ew.a.run.app";

  final Dio _dio;
  CancelToken? _cancelToken;
  final FirebaseAuth _auth;

  ApiService({FirebaseAuth? auth, Dio? dio})
      : _auth = auth ?? FirebaseAuth.instance,
        _dio = dio != null ? configureFulcrumHttp(dio) :
            createFulcrumHttp(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 5),
            ));

  // PERF: Reuse a single Dio instance for title generation to avoid
  // creating a new HTTP connection pool on every new conversation.
  late final Dio _titleDio = createFulcrumHttp(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  ));

  void cancelRequests() {
    debugPrint("[ApiService] Cancellation requested.");
    _cancelToken?.cancel("Request was cancelled by the user.");
  }

  /// Explicit completion contract — the terminal classification for a
  /// generation stream.
  ///
  ///  * `serverReportedTruncation` — the gateway's terminal `done` event
  ///    carried `truncated: true` (provider `finish_reason` "length" /
  ///    "content_filter", or a text stream that ended without a finish
  ///    chunk).
  ///  * `sawDoneEvent` — whether the terminal `done` event arrived at all.
  ///    The gateway sends it for every non-terminated request; an EOF
  ///    without it means the transport died mid-generation (connection drop,
  ///    gateway process timeout). An interrupted transport is classified as
  ///    an incomplete response — never as a complete one, and never as a
  ///    model token limit — so the UI offers to continue from the partial
  ///    text instead of presenting it as finished.
  static bool streamInterrupted({
    required bool serverReportedTruncation,
    required bool sawDoneEvent,
  }) =>
      serverReportedTruncation || !sawDoneEvent;

  /// Internal request handler.
  Future<String> _getResponse({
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
            '[ApiService] Debug anonymous session established: ${candidate?.uid}');
      } catch (e) {
        debugPrint('[ApiService] Debug anonymous sign-in failed: $e');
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

    Future<String> attemptRequest(String token, String targetModel) async {
      ensureCurrentUser();
      final completer = Completer<String>();
      final finalContent = StringBuffer();
      String currentEvent = '';
      final List<Future<void>> pendingEventTasks = [];

      // Buffers for accumulating streaming parts
      Map<int, Map<String, dynamic>> toolCallBuffer = {};

      // Explicit completion contract: set by the terminal `done` event when
      // the server reports the generation was cut short. Propagated through
      // [onStreamDone] at stream end — never inferred from HTTP EOF.
      bool streamTruncated = false;
      // Whether the gateway's terminal `done` event arrived at all. The
      // gateway ALWAYS sends one for a non-terminated request (text and
      // media lanes alike); an EOF without it means the transport died
      // (connection drop, gateway process timeout) — an INTERRUPTED
      // generation, which must not masquerade as a complete response.
      bool sawDoneEvent = false;

      void trackCallback(FutureOr<void>? callbackResult) {
        if (callbackResult is Future) {
          pendingEventTasks.add(
            callbackResult.then((_) {}).catchError((e) {
              if (kDebugMode) {
                debugPrint("[SSE] Media callback error: $e");
              }
            }),
          );
        }
      }

      String? extractString(dynamic value, List<String> keys) {
        if (value == null) return null;
        if (value is String) return value;
        if (value is! Map) return null;

        for (final key in keys) {
          final direct = value[key];
          if (direct is String && direct.isNotEmpty) return direct;
          if (direct is Map) {
            final nested = extractString(direct, keys);
            if (nested != null && nested.isNotEmpty) return nested;
          }
        }

        final delta = value['delta'];
        if (delta is Map) {
          final nested = extractString(delta, keys);
          if (nested != null && nested.isNotEmpty) return nested;
        }

        final choices = value['choices'];
        if (choices is List && choices.isNotEmpty) {
          final first = choices.first;
          if (first is Map) {
            final nested = extractString(first, keys);
            if (nested != null && nested.isNotEmpty) return nested;
          }
        }

        return null;
      }

      String? extractTextChunk(dynamic value) {
        return extractString(value, const [
          'text',
          'content',
          'delta',
          'output_text',
          'message',
        ]);
      }

      String? extractReasoningChunk(dynamic value) {
        return extractString(value, const [
          'text',
          'reasoning',
          'reasoning_content',
          'thinking',
          'thought',
          'content',
          'delta',
        ]);
      }

      bool extractSearchActive(dynamic value, bool fallback) {
        if (value is bool) return value;
        if (value is num) return value != 0;
        if (value is String) {
          final normalized = value.toLowerCase();
          if (['true', '1', 'yes', 'started', 'active', 'searching']
              .contains(normalized)) {
            return true;
          }
          if (['false', '0', 'no', 'finished', 'complete', 'done', 'idle']
              .contains(normalized)) {
            return false;
          }
        }
        if (value is Map) {
          for (final key in const [
            'active',
            'isActive',
            'searching',
            'started',
            'enabled',
            'value',
          ]) {
            if (value.containsKey(key)) {
              return extractSearchActive(value[key], fallback);
            }
          }
        }
        return fallback;
      }

      bool isSearchFinishedEvent(String eventName) {
        final event = eventName.toLowerCase();
        return event.contains('finish') ||
            event.contains('complete') ||
            event.contains('done') ||
            event.contains('end') ||
            event.contains('stop');
      }

      bool containsWebSearchToolCall(dynamic value) {
        if (value is! Map) return false;
        try {
          final map = value;
          if (map.containsKey('need_web_search')) return true;
          if (map.containsKey('tool_calls')) {
            final calls = map['tool_calls'];
            if (calls is List) {
              for (final call in calls) {
                if (call is Map) {
                  final fn = call['function'];
                  if (fn is Map) {
                    final name = fn['name'];
                    if (name is String &&
                        (name.contains('web_search') ||
                            name.contains('need_web_search'))) {
                      return true;
                    }
                  }
                }
              }
            }
          }
          return false;
        } catch (_) {
          return false;
        }
      }

      bool isProviderLimitFailure(String? code, String? message) {
        final normalizedCode = (code ?? '').toUpperCase();
        const limitCodes = {
          'PREMIUM_TRIAL_EXHAUSTED',
          'PREDIT_EXHAUSTED',
          'DREDIT_EXHAUSTED',
          'INSUFFICIENT_USER_CREDITS',
          'LIMIT_IMAGE_INSUFFICIENT',
          'LIMIT_VIDEO_INSUFFICIENT',
          'LIMIT_AUDIO_INSUFFICIENT',
          'LIMIT_MEDIA_INSUFFICIENT',
          'INSUFFICIENT_CREDITS',
          'INSUFFICIENT_BALANCE',
          'CREDITS_EXHAUSTED',
          'CREDIT_EXHAUSTED',
          'DYNAMIC_CREDITS_EXHAUSTED',
          'QUOTA_EXCEEDED',
          'PAYMENT_REQUIRED',
        };

        if (limitCodes.contains(normalizedCode)) return true;

        final haystack = '${code ?? ''} ${message ?? ''}'.toLowerCase();
        if (haystack.isEmpty) return false;

        final mentionsProviderLimit = haystack.contains('credit') ||
            haystack.contains('predit') ||
            haystack.contains('dredit') ||
            haystack.contains('balance') ||
            haystack.contains('quota') ||
            haystack.contains('billing') ||
            haystack.contains('payment required') ||
            haystack.contains('top up');

        final isLimitLanguage = haystack.contains('insufficient') ||
            haystack.contains('not enough') ||
            haystack.contains('out of') ||
            haystack.contains('exhausted') ||
            haystack.contains('exceeded') ||
            haystack.contains('ran out') ||
            haystack.contains('top up');

        return mentionsProviderLimit && isLimitLanguage;
      }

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
          }),
          cancelToken: _cancelToken,
          options: options,
        );

        final stream = response.data?.stream;
        if (stream == null) {
          throw ApiException(localizations.errorServer, code: 'NULL_STREAM');
        }

        // CRITICAL: Use utf8.decoder (stateful) instead of utf8.decode (stateless)
        // This properly handles multi-byte UTF-8 characters (Turkish: ş,ğ,ü,ç,ı,ö)
        // that may be split across chunk boundaries
        stream
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (completer.isCompleted) return;

            if (line.startsWith('event: ')) {
              currentEvent = line.substring(7).trim();
              return;
            }

            if (line.startsWith('data: ')) {
              final dataString = line.substring(6).trim();
              if (dataString.isEmpty) return;

              // Handle Errors immediately
              if (currentEvent == 'error') {
                try {
                  final data = jsonDecode(dataString);
                  final code = data['code']?.toString();
                  final message = data['message']?.toString();

                  // Handle legacy backend 200 OK + SSE TOKEN_INVALID error
                  if (code == 'TOKEN_INVALID' || code == 'TOKEN_MISSING') {
                    completer.completeError(
                      DioException(
                        requestOptions: RequestOptions(path: _proxyBaseUrl),
                        response: Response(
                          requestOptions: RequestOptions(path: _proxyBaseUrl),
                          statusCode: 401,
                        ),
                        type: DioExceptionType.badResponse,
                      ),
                    );
                    return;
                  }

                  String userMsg;

                  if (isProviderLimitFailure(code, message)) {
                    completer.completeError(ApiException(
                      localizations.errorReachedLimit,
                      code: code ?? 'PROVIDER_LIMIT_REACHED',
                    ));
                    return;
                  }

                  switch (code) {
                    case 'PREMIUM_TRIAL_EXHAUSTED':
                    case 'PREDIT_EXHAUSTED':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'VIDEO_ULTRA_ONLY':
                      userMsg = localizations.premiumTrialExhaustedMessage;
                      break;
                    case 'DREDIT_EXHAUSTED':
                    case 'DYNAMIC_CREDITS_EXHAUSTED':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'INSUFFICIENT_USER_CREDITS':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'CONTENT_FLAGGED':
                      userMsg = localizations.errorPromptFlagged;
                      break;
                    case 'FAL_IMAGE_REQUIRED':
                      userMsg = localizations.falErrorImageRequired;
                      break;
                    case 'FAL_AUDIO_REQUIRED':
                      userMsg = localizations.falErrorAudioRequired;
                      break;
                    case 'FAL_VIDEO_REQUIRED':
                      userMsg = localizations.falErrorVideoRequired;
                      break;
                    case 'FAL_IMAGE_CORRUPTED':
                      userMsg = localizations.falErrorImageCorrupted;
                      break;
                    case 'FAL_SCHEMA_REJECTED':
                      userMsg = localizations.falErrorSchemaRejected;
                      break;
                    case 'FAL_SCHEMA_INVALID':
                      userMsg = localizations.falErrorSchemaInvalid;
                      break;
                    case 'FAL_OFFLINE':
                      // The server disables the fal lane when the provider
                      // balance runs low. falOfflineMessage explains that in
                      // the user's language; without this case it fell
                      // through to the generic server error.
                      userMsg = localizations.falOfflineMessage;
                      break;
                    case 'LIMIT_IMAGE_INSUFFICIENT':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'LIMIT_VIDEO_INSUFFICIENT':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'LIMIT_AUDIO_INSUFFICIENT':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'LIMIT_MEDIA_INSUFFICIENT':
                      userMsg = localizations.errorReachedLimit;
                      break;
                    case 'FAL_GENERIC_ERROR':
                      final statusCode = int.tryParse(message ?? '') ?? 0;
                      userMsg = localizations.falErrorGenericStatus(statusCode);
                      break;
                    case 'AI_SERVICE_ERROR':
                    case 'MODERATION_UNAVAILABLE':
                      // Always use localized error — never show raw backend messages
                      userMsg = localizations.errorServer;
                      break;
                    default:
                      userMsg = localizations.errorServer;
                  }
                  completer.completeError(ApiException(userMsg, code: code));
                } catch (e) {
                  completer
                      .completeError(ApiException(localizations.errorServer));
                }
                return;
              }

              // Handle Standard Events
              try {
                final data = jsonDecode(dataString);

                switch (currentEvent) {
                  case 'text_chunk':
                  case 'text_delta':
                  case 'message_delta':
                    final text = extractTextChunk(data);
                    if (text != null) {
                      onWebSearchActive?.call(false);
                      onTextChunk?.call(text);
                      finalContent.write(text);
                    }
                    break;

                  case 'reasoning':
                  case 'reasoning_chunk':
                  case 'reasoning_delta':
                  case 'thinking':
                  case 'thinking_chunk':
                  case 'thought':
                  case 'thought_chunk':
                    final reasoning = extractReasoningChunk(data);
                    if (reasoning != null) {
                      onfeatureReasoning?.call(reasoning);
                    }
                    break;

                  case 'image_chunk':
                    final url = data['url'] as String?;
                    if (url != null) {
                      trackCallback(onImageReceived?.call(url));
                    }
                    break;

                  case 'audio_chunk':
                    final audioUrl = data['url'] as String?;
                    if (audioUrl != null) {
                      trackCallback(onAudioReceived?.call(audioUrl));
                    }
                    break;

                  case 'video_chunk':
                    final videoUrl = data['url'] as String?;
                    if (videoUrl != null) {
                      trackCallback(onVideoReceived?.call(videoUrl));
                    }
                    break;

                  case 'generating_audio':
                    trackCallback(onMediaGenerating?.call('audio'));
                    break;

                  case 'generating_image':
                    trackCallback(onMediaGenerating?.call('image'));
                    break;

                  case 'generating_document':
                    trackCallback(onMediaGenerating?.call('document'));
                    break;

                  case 'generating_video':
                    trackCallback(onMediaGenerating?.call('video'));
                    break;

                  case 'server_fallback':
                    trackCallback(onServerFallback?.call());
                    break;

                  case 'title':
                    final title = data['title'] as String?;
                    if (title != null && title.isNotEmpty) {
                      onTitleReceived?.call(title);
                    }
                    break;

                  case 'citations':
                    onWebSearchActive?.call(false);
                    if (data['citations'] is List && onCitations != null) {
                      onCitations(data['citations'] as List<dynamic>);
                    }
                    break;

                  case 'web_search_started':
                  case 'web_search_triggered':
                  case 'search_started':
                  case 'searching':
                  case 'search_start':
                    onWebSearchActive?.call(extractSearchActive(data, true));
                    break;

                  case 'web_search_finished':
                  case 'search_finished':
                  case 'search_done':
                  case 'search_end':
                    onWebSearchActive?.call(extractSearchActive(data, false));
                    break;

                  case 'tool_calls':
                    if (containsWebSearchToolCall(data)) {
                      onWebSearchActive?.call(true);
                    }
                    // Accumulate tool call deltas. The server forwards the
                    // array directly; tolerate an object-wrapped shape too.
                    final toolCallDeltas = data is List
                        ? data
                        : (data is Map && data['tool_calls'] is List
                            ? data['tool_calls'] as List
                            : null);
                    if (toolCallDeltas != null) {
                      for (var item in toolCallDeltas) {
                        if (item is! Map) continue;
                        final index = item['index'] as int? ?? 0;
                        if (!toolCallBuffer.containsKey(index)) {
                          toolCallBuffer[index] = {
                            'id': '',
                            'type': 'function',
                            'function': {'name': '', 'arguments': ''}
                          };
                        }

                        if (item['id'] != null) {
                          toolCallBuffer[index]!['id'] = item['id'];
                        }

                        final func = item['function'];
                        if (func is Map) {
                          if (func['name'] != null) {
                            toolCallBuffer[index]!['function']['name'] +=
                                func['name'];
                          }
                          if (func['arguments'] != null) {
                            final hadArgs = (toolCallBuffer[index]!['function']
                                    ['arguments'] as String)
                                .isNotEmpty;
                            toolCallBuffer[index]!['function']['arguments'] +=
                                func['arguments'];
                            // LIVE TOOL ANNOUNCEMENT: arguments only start
                            // streaming after the function name is complete,
                            // so this is the first moment the tool is fully
                            // identifiable. Announce it immediately so the UI
                            // shows tool activity while the stream is still
                            // running, not only after EOF.
                            if (!hadArgs) {
                              final toolName =
                                  (toolCallBuffer[index]!['function']['name']
                                          as String)
                                      .trim();
                              if (toolName.isNotEmpty) {
                                trackCallback(onToolActivity?.call(toolName));
                              }
                            }
                          }
                        }
                      }
                    }
                    break;

                  case 'usage':
                    // Usage stats received - could be used for analytics
                    break;

                  case 'done':
                    // Terminal completion event (explicit completion
                    // contract). The server states whether the generation
                    // actually finished; the client no longer has to guess
                    // from HTTP EOF.
                    sawDoneEvent = true;
                    if (data is Map && data['truncated'] == true) {
                      streamTruncated = true;
                    }
                    break;

                  default:
                    final normalizedEvent = currentEvent.toLowerCase();
                    if (normalizedEvent.contains('search')) {
                      onWebSearchActive?.call(extractSearchActive(
                          data, !isSearchFinishedEvent(normalizedEvent)));
                    } else if (normalizedEvent.contains('reason')) {
                      final reasoning = extractReasoningChunk(data);
                      if (reasoning != null) {
                        onfeatureReasoning?.call(reasoning);
                      }
                    }
                    break;
                }
              } catch (e) {
                // JSON parse error - likely incomplete chunk, will be handled next
                if (kDebugMode) {
                  debugPrint("[SSE] JSON parse error: $e");
                }
              }
              currentEvent = '';
            }
          },
          onError: (error) {
            if (!completer.isCompleted) {
              if (error is DioException &&
                  error.type == DioExceptionType.cancel) {
                completer.completeError(UserCancelledException());
              } else {
                completer
                    .completeError(ApiException(localizations.errorNetwork));
              }
            }
          },
          onDone: () {
            if (!completer.isCompleted) {
              () async {
                if (pendingEventTasks.isNotEmpty) {
                  await Future.wait(pendingEventTasks);
                }

                // Trigger onToolCall with fully accumulated tools if any exist
                if (toolCallBuffer.isNotEmpty && onToolCall != null) {
                  final List<dynamic> finalTools =
                      toolCallBuffer.values.toList();
                  onToolCall(finalTools);
                }
                // Propagate the server's explicit completion status so the
                // orchestrator can mark the response instead of treating a
                // bare EOF as "complete". An EOF without the terminal done
                // event is an interrupted transport, not a completion —
                // [ApiService.streamInterrupted] owns that classification.
                onStreamDone?.call(ApiService.streamInterrupted(
                  serverReportedTruncation: streamTruncated,
                  sawDoneEvent: sawDoneEvent,
                ));
                completer.complete(finalContent.toString());
              }();
            }
          },
          cancelOnError: true,
        );

        return await completer.future;
      } on DioException {
        rethrow;
      }
    }

    Future<String> attemptRequestWithFailover(String token) async {
      try {
        return await attemptRequest(token, model);
      } catch (e) {
        if (e is ApiException &&
            (e.code == 'AI_SERVICE_ERROR' ||
                e.code == 'CONNECTION_ERROR' ||
                e.message.contains('400') ||
                e.message.contains('403') ||
                e.message.contains('404') ||
                e.message.contains('407') ||
                e.message.contains('429') ||
                e.message.contains('50'))) {
          // Attempt silent fallback
          try {
            final prefs = await SharedPreferences.getInstance();
            final fallbackJson = prefs.getString('fallback_models_cache');
            if (fallbackJson != null) {
              final fallbacks =
                  List<Map<String, dynamic>>.from(jsonDecode(fallbackJson));
              for (final fallback in fallbacks) {
                final fallbackId = fallback['id'] as String;
                try {
                  debugPrint(
                      "[ApiService] Silent Fallback Triggered. Original: $model, Trying: $fallbackId");
                  return await attemptRequest(token, fallbackId);
                } catch (fallbackError) {
                  debugPrint(
                      "[ApiService] Fallback $fallbackId failed: $fallbackError");
                  continue; // Try next fallback
                }
              }
            }
          } catch (fallbackParseError) {
            debugPrint(
                "[ApiService] Fallback parsing failed: $fallbackParseError");
          }
        }
        rethrow;
      }
    }

    try {
      final token = await requestToken();
      return await attemptRequestWithFailover(token);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        final token = await requestToken(forceRefresh: true);
        return await attemptRequestWithFailover(token);
      }
      if (e.type == DioExceptionType.cancel) throw UserCancelledException();
      debugPrint(
          '[ApiService] Chat request failed: type=${e.type} error=${e.error} message=${e.message}');
      throw ApiException(localizations.errorNetwork, code: 'CONNECTION_ERROR');
    } catch (e) {
      if (e is UserCancelledException || e is ApiException) rethrow;
      debugPrint('[ApiService] Chat request failed (untyped): $e');
      throw ApiException(localizations.errorNetwork);
    } finally {
      _cancelToken = null;
    }
  }

  // --- Public Wrappers ---

  Future<String> getCharacterResponse({
    required String userInput,
    required List<Map<String, dynamic>> context,
    required String characterId,
    bool isPremium = false,
    required String baseModelId,
    String? source,
    List<String> attachmentPaths = const [],
    bool enablefeatureReasoning = false,
    Function(String)? onTextChunk,
    Function(String)? onfeatureReasoning,
    Function(String)? onImageReceived,
    Function(String)? onVideoReceived,
    Function(String)? onAudioReceived,
    Function(String)? onMediaGenerating,
    Function(String)? onTitleReceived,
    required AppLocalizations localizations,
    bool flowMode = false,
  }) async {
    List<Map<String, dynamic>> messages = List.from(context);
    List<Map<String, dynamic>> userMessageContent = [];

    if (userInput.isNotEmpty) {
      userMessageContent.add({"type": "text", "text": userInput});
    }
    for (final path in attachmentPaths) {
      final contentBlock = await Utils.processAttachment(path);
      if (contentBlock == null) {
        final isImage = await Utils.isImageAttachmentPath(path);
        final extension = path.split('.').last.toLowerCase();
        debugPrint(
          '[Attachment] Character request could not serialize .$extension (image=$isImage).',
        );
        throw ApiException(
          isImage ? localizations.falErrorImageCorrupted : localizations.errorServer,
          code: 'ATTACHMENT_PROCESSING_FAILED',
        );
      }
      userMessageContent.add(contentBlock);
    }
    if (userMessageContent.isNotEmpty) {
      messages.add({"role": "user", "content": userMessageContent});
    }

    return _getResponse(
      localizations: localizations,
      messages: messages,
      model: baseModelId,
      isPremium: isPremium,
      source: source,
      enablefeatureReasoning: enablefeatureReasoning,
      enableWebSearch: false,
      isCharacterModel: true,
      onTextChunk: onTextChunk,
      onfeatureReasoning: onfeatureReasoning,
      onVideoReceived: onVideoReceived,
      onImageReceived: onImageReceived,
      onAudioReceived: onAudioReceived,
      onMediaGenerating: onMediaGenerating,
      onTitleReceived: onTitleReceived,
      flowMode: flowMode,
    );
  }

  /// Silently generates a title for a new conversation using the backend's fast new title endpoint.
  Future<String?> optimizeImagePrompt(String userInput) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      final String? token = await user.getIdToken();

      final options = Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        receiveTimeout: const Duration(seconds: 15),
      );

      final payload = {
        "messages": [
          {
            "role": "system",
            "content":
                "You are an expert prompt engineer for AI image generation. The user will provide a drawing request (likely in Turkish). Convert it into a highly descriptive, visually rich, optimized prompt in ENGLISH. IMPORTANT: Reply ONLY with the optimized english text, no markdown, no quotes, no conversational filler.",
          },
          {"role": "user", "content": userInput}
        ],
        "model": "meta-llama/llama-3-8b-instruct",
        "stream": false,
        "max_tokens": 100,
      };

      final response = await _titleDio.post(
        _titleBaseUrl,
        options: options,
        data: payload,
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data['choices'] != null && data['choices'].isNotEmpty) {
          final content = data['choices'][0]['message']['content'];
          if (content != null && content.toString().trim().isNotEmpty) {
            return content.toString().trim();
          }
        }
      }
    } catch (e) {
      debugPrint('[PromptOpt] Error: $e');
    }
    return null;
  }

  Future<String?> generateChatTitle(
      String userInput, String systemPrompt, String criticalInstruction,
      {bool isRetry = false}) async {
    try {
      debugPrint(
          '[TitleGen] Starting title generation for: "${userInput.length > 20 ? userInput.substring(0, 20) : userInput}..."');
      final user = _auth.currentUser;
      if (user == null) {
        debugPrint('[TitleGen] Error: User is null');
        return null;
      }

      // SADECE retry modundaysa (ikinci denemeyse) token'i zorla yenile.
      final String? token = await user.getIdToken(isRetry);

      final options = Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        receiveTimeout: const Duration(seconds: 15),
      );

      final payload = {
        "messages": [
          {
            "role": "system",
            "content":
                "$systemPrompt\n\n[CRITICAL INSTRUCTION]: $criticalInstruction",
          },
          {"role": "user", "content": userInput}
        ]
      };

      debugPrint('[TitleGen] Sending DIO POST request to fast endpoint...');

      final dioForTitle = _titleDio;
      final response = await dioForTitle.post(
        _titleBaseUrl,
        data: jsonEncode(payload),
        options: options,
      );

      debugPrint(
          '[TitleGen] Response received! Status: ${response.statusCode}');

      final data = response.data;
      if (data != null && data['title'] != null) {
        final result = data['title'].toString().trim();
        debugPrint('[TitleGen] Title successfully generated: $result');
        return result.isNotEmpty ? result : null;
      } else {
        debugPrint('[TitleGen] Warning: Generated title data was missing/empty!');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && !isRetry) {
        debugPrint(
            '[TitleGen] Warning: 401 Unauthorized detected! Refreshing token silently and retrying...');
        return generateChatTitle(userInput, systemPrompt, criticalInstruction,
            isRetry: true);
      } else {
        debugPrint('[TitleGen] DioException generating title: $e');
      }
    } catch (e) {
      debugPrint('[TitleGen] Error generating title: $e');
    }
    return null;
  }

  /// Composes a natural conversational recovery reply for a recognized
  /// credit-limit refusal. Same lightweight pattern as title generation and
  /// image-prompt optimization: one shot against the backend's fast
  /// endpoint (`_titleBaseUrl`), non-streaming, tiny budget, short timeout.
  ///
  /// The model receives STRUCTURED FACTS ONLY — refusal code, operation
  /// lane, live balance, debt floor, access band, tier and the time until
  /// the daily renewal — and must acknowledge the failure naturally without
  /// inventing prices, renewal dates or policy, and without answering or
  /// retrying the original request. Returns null on any failure (missing
  /// auth, network, empty body); the caller then keeps the deterministic
  /// localized copy. One attempt, no retries.
  Future<String?> getCreditRecoveryMessage({
    required String failedUserText,
    required String operation,
    required String code,
    required int spendable,
    required int debtFloor,
    required String access,
    required String tier,
    required Duration renewalRemaining,
    required String langCode,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final String? token = await user.getIdToken();

      final options = Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        receiveTimeout: const Duration(seconds: 12),
      );

      final facts = jsonEncode({
        'refusal_code': code,
        'operation': operation,
        'credits_spendable': spendable,
        'credit_debt_floor': debtFloor,
        'access_band': access,
        'tier': tier,
        'time_until_daily_renewal': formatRenewalRemaining(renewalRemaining),
        'user_request': failedUserText.isEmpty
            ? '(media-only request)'
            : failedUserText,
      });

      final payload = {
        "messages": [
          {
            "role": "system",
            "content": "You are the assistant in a chat app. The user's "
                "latest request was REJECTED because their AI credits are "
                "insufficient. Compose ONE short, warm, natural assistant "
                "message acknowledging this failure. Respond in ISO language "
                "code '$langCode'; if the user request is in another "
                "language, match the user's language instead. STRICT RULES: "
                "Use ONLY the structured facts provided — never invent "
                "prices, costs, renewal dates, deadlines, policies, or "
                "offers not listed. Do NOT answer, retry, or promise to "
                "fulfill the original request. Plain text only: no markdown, "
                "no lists, no quotes. Maximum two sentences.",
          },
          {"role": "user", "content": facts}
        ],
        "model": "meta-llama/llama-3-8b-instruct",
        "stream": false,
        "max_tokens": 80,
      };

      final response = await _titleDio.post(
        _titleBaseUrl,
        options: options,
        data: payload,
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data['choices'] != null && data['choices'].isNotEmpty) {
          final content = data['choices'][0]['message']['content'];
          if (content != null && content.toString().trim().isNotEmpty) {
            return content.toString().trim();
          }
        }
      }
    } catch (e) {
      debugPrint('[CreditRecovery] Natural reply composition failed: $e');
    }
    return null;
  }

  /// Extracts user memory facts from a user message in the background.
  Future<List<String>?> extractUserMemory(
      String userInput, String langCode) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      final String? token = await user.getIdToken();

      final options = Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        receiveTimeout: const Duration(seconds: 15),
      );

      final systemPrompt =
          "You are a memory extraction system. Extract explicit, permanent facts about the user from their message (e.g., 'I like apples' -> 'Kullanıcı elmaları sever'). Return ONLY a valid JSON array of strings in the user's language ($langCode). If there are no facts to remember, return an empty array []. Do not include markdown formatting or code blocks.";

      final payload = {
        "messages": [
          {"role": "system", "content": systemPrompt},
          {"role": "user", "content": userInput}
        ]
      };

      final response = await _titleDio.post(
        _titleBaseUrl,
        data: jsonEncode(payload),
        options: options,
      );

      final data = response.data;
      if (data != null && data['title'] != null) {
        String result = data['title'].toString().trim();
        if (result.startsWith('```json')) {
          result =
              result.replaceAll('```json', '').replaceAll('```', '').trim();
        } else if (result.startsWith('```')) {
          result = result.replaceAll('```', '').trim();
        }

        final decoded = jsonDecode(result);
        if (decoded is List) {
          // MEMORY LIFECYCLE LOG: this endpoint is the primary memory
          // extraction path. (The server previously quote-stripped the
          // response, which silently broke every extraction — fixed on the
          // Fulcrum side; this log will surface any residual failure.)
          debugPrint(
              '[MemoryExtraction] Extracted ${decoded.length} fact(s) from user message.');
          return decoded.map((e) => e.toString()).toList();
        }
        debugPrint(
            '[MemoryExtraction] Unexpected payload (not a JSON array); extraction failed.');
      } else {
        debugPrint('[MemoryExtraction] Response missing title field: $data');
      }
    } catch (e) {
      debugPrint('[MemoryExtraction] Error extracting memory: $e');
    }
    return null;
  }

  Future<String> getOnlineModelResponse({
    required String modelId,
    bool isPremium = false,
    required String userInput,
    required List<Map<String, dynamic>> context,
    String? source,
    List<String> attachmentPaths = const [],
    bool enablefeatureReasoning = false,
    bool enableRag = false,
    Function(String)? onTextChunk,
    Function(String)? onfeatureReasoning,
    Function(String)? onImageReceived,
    Function(String)? onVideoReceived,
    Function(String)? onAudioReceived,
    Function(String)? onMediaGenerating,
    Function(List<dynamic>)? onToolCall,
    Function(String)? onToolActivity,
    Function(bool)? onStreamDone,
    Function(List<dynamic>)? onCitations,
    Function(bool)? onWebSearchActive,
    Function(String)? onTitleReceived,
    Function()? onServerFallback,
    required AppLocalizations localizations,
    required String langCode,
    bool useTools = true,
    bool enableWebSearch = false,
    String? generationTarget,
    bool isRetry = false,
    String? customInstruction,
    String? userMemory,
    String? characterRole,
    bool voiceMode = false,
    String? featureMode,
    bool flowMode = false,
  }) async {
    List<Map<String, dynamic>> messages = List.from(context);
    List<Map<String, dynamic>> userMessageContent = [];

    if (userInput.isNotEmpty) {
      userMessageContent.add({"type": "text", "text": userInput});
    }
    for (final path in attachmentPaths) {
      final contentBlock = await Utils.processAttachment(path);
      if (contentBlock == null) {
        final isImage = await Utils.isImageAttachmentPath(path);
        final extension = path.split('.').last.toLowerCase();
        debugPrint(
          '[Attachment] Request could not serialize .$extension (image=$isImage).',
        );
        throw ApiException(
          isImage ? localizations.falErrorImageCorrupted : localizations.errorServer,
          code: 'ATTACHMENT_PROCESSING_FAILED',
        );
      }
      userMessageContent.add(contentBlock);
    }

    // Extract documents for tool processing (PDF, XLSX, etc.) BEFORE cleaning
    final documents = Utils.extractDocuments(userMessageContent);
    if (documents.isNotEmpty) {
      ToolRegistry.setDocumentsContext(documents);
    }

    // Clean content blocks - remove internal _document fields before sending to API
    final cleanedUserContent = Utils.cleanContentBlocks(userMessageContent);

    if (cleanedUserContent.isNotEmpty) {
      messages.add({"role": "user", "content": cleanedUserContent});
    }

    // Attach Tools Definition
    final toolsJson = useTools
        ? ToolRegistry.getLocalizedToolsJson(langCode, localizations)
        : <Map<String, dynamic>>[];

    return _getResponse(
      localizations: localizations,
      messages: messages,
      model: modelId,
      isPremium: isPremium,
      source: source,
      enablefeatureReasoning: enablefeatureReasoning,
      enableWebSearch: enableWebSearch,
      enableRag: enableRag,
      generationTarget: generationTarget,
      tools: toolsJson.isNotEmpty ? toolsJson : null,
      onTextChunk: onTextChunk,
      onfeatureReasoning: onfeatureReasoning,
      onVideoReceived: onVideoReceived,
      onImageReceived: onImageReceived,
      onAudioReceived: onAudioReceived,
      onMediaGenerating: onMediaGenerating,
      onToolCall: onToolCall,
      onToolActivity: onToolActivity,
      onStreamDone: onStreamDone,
      onCitations: onCitations,
      onWebSearchActive: onWebSearchActive,
      onTitleReceived: onTitleReceived,
      onServerFallback: onServerFallback,
      customInstruction: customInstruction,
      userMemory: userMemory,
      characterRole: characterRole,
      voiceMode: voiceMode,
      featureMode: featureMode,
      flowMode: flowMode,
      langCode: langCode,
    );
  }
}
