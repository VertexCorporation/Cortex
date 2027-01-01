part of '../api.dart';

extension _ApiEvents on ApiService {
  void _listenForResponse(
    Stream<List<int>> stream, {
    required Completer<String> completer,
    required Set<dynamic> offered,
    required AppLocalizations localizations,
    required String generationId,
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
  }) {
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
    bool malformedToolBatch = false;
    void trackCallback(FutureOr<void>? callbackResult) {
      if (callbackResult is Future) {
        pendingEventTasks.add(
          callbackResult.then((_) {}).catchError((e) {
            if (kDebugMode) {
              debugPrint("[SSE] Media callback error");
            }
          }),
        );
      }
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
            if (finalContent.isNotEmpty) {
              onStreamDone?.call(true);
              completer.complete(finalContent.toString());
              return;
            }
            try {
              final data = jsonDecode(dataString);
              final code = data['code']?.toString();
              final message = data['message']?.toString();
              debugPrint('[ChatRequest] GenID: $generationId | SSE failure: $code');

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

              if (chatCreditCodes.contains(code)) {
                completer.completeError(ApiException(
                  localizations.errorReachedLimit,
                  code: code,
                ));
                return;
              }

              switch (code) {
                case 'IMAGE_EDIT_FAILED':
                  userMsg = localizations.chatImageEditFailed;
                  break;
                case 'MEDIA_GENERATION_FAILED':
                case 'MEDIA_GENERATION_UNAVAILABLE':
                case 'FAL_OFFLINE':
                  userMsg = localizations.chatMediaFailed;
                  break;
                case 'PROVIDER_RATE_LIMITED':
                case 'RATE_LIMITED':
                case 'RATE_LIMIT_EXCEEDED':
                  userMsg = localizations.chatServiceBusy;
                  break;
                case 'VIDEO_ULTRA_ONLY':
                  userMsg = localizations.premiumTrialExhaustedMessage;
                  break;
                case 'SAFETY_BLOCKED':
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
                case 'FAL_GENERIC_ERROR':
                  final statusCode = int.tryParse(message ?? '') ?? 0;
                  userMsg = localizations.falErrorGenericStatus(statusCode);
                  break;
                case 'DUPLICATE_TURN':
                  userMsg = localizations.duplicateTurn;
                  break;
                case 'SERVICE_UNAVAILABLE':
                  userMsg = localizations.chatServiceBusy;
                  break;
                case 'VISION_UNAVAILABLE':
                  userMsg = localizations.visionUnavailable;
                  break;
                case 'MODEL_UNAVAILABLE':
                  userMsg = localizations.errorNoModelsAvailable;
                  break;
                case 'PROVIDER_UNAVAILABLE':
                case 'ALL_ROUTES_EXHAUSTED':
                  userMsg = localizations.chatServiceBusy;
                  break;
                case 'AI_SERVICE_ERROR':
                  userMsg = offered.any((name) =>
                          name is String && name.startsWith('cortex_plugin_'))
                      ? localizations.chatServiceBusy
                      : localizations.errorServer;
                  break;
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
                final text = _extractTextChunk(data);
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
                final reasoning = _extractReasoningChunk(data);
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
                onWebSearchActive?.call(_extractSearchActive(data, true));
                break;

              case 'web_search_finished':
              case 'search_finished':
              case 'search_done':
              case 'search_end':
                onWebSearchActive?.call(_extractSearchActive(data, false));
                break;

              case 'tool_calls':
                if (_containsWebSearchToolCall(data)) {
                  onWebSearchActive?.call(true);
                }
                // Accumulate tool call deltas. The server forwards the
                // array directly; tolerate an object-wrapped shape too.
                final toolCallDeltas = data is List
                    ? data
                    : (data is Map && data['tool_calls'] is List
                        ? data['tool_calls'] as List
                        : null);
                if (toolCallDeltas == null || toolCallDeltas.isEmpty || sawDoneEvent) {
                  malformedToolBatch = true;
                  break;
                }
                if (!malformedToolBatch) {
                  for (final (position, item) in toolCallDeltas.indexed) {
                    if (item is! Map) {
                      malformedToolBatch = true;
                      break;
                    }
                    // Some providers send a completed parallel batch without
                    // indices, others send indexed string fragments.
                    final index = item['index'] as int? ?? position;
                    if (index < 0 || index >= 8) {
                      malformedToolBatch = true;
                      break;
                    }
                    if (!toolCallBuffer.containsKey(index)) {
                      toolCallBuffer[index] = {
                        'id': '',
                        'type': 'function',
                        'function': {'name': '', 'arguments': ''}
                      };
                    }

                    if (item['id'] != null) {
                      final previous = toolCallBuffer[index]!['id'];
                      if (previous != '' && previous != item['id']) {
                        malformedToolBatch = true;
                        break;
                      }
                      toolCallBuffer[index]!['id'] = item['id'];
                    }

                    final func = item['function'];
                    if (func is Map) {
                      if (func['name'] != null) {
                        toolCallBuffer[index]!['function']['name'] +=
                            func['name'];
                      }
                      if (func['arguments'] != null) {
                        final prior = toolCallBuffer[index]!['function']['arguments'] as String;
                        final raw = func['arguments'];
                        final fragment = raw is Map && prior.isEmpty ? jsonEncode(raw) : raw;
                        if (fragment is! String || prior.length + fragment.length > 64000) {
                          malformedToolBatch = true;
                          break;
                        }
                        final hadArgs = prior.isNotEmpty;
                        toolCallBuffer[index]!['function']['arguments'] += fragment;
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
                final model = data is Map ? data['responseModel'] : null;
                if (model is String && model.trim().isNotEmpty && model.length <= 200 &&
                    model != 'cortex/auto' && model != 'dynamic') {
                  onResponseModel?.call(model.trim());
                }
                // Terminal completion event (explicit completion
                // contract). The server states whether the generation
                // actually finished; the client no longer has to guess
                // from HTTP EOF.
                sawDoneEvent = true;
                if (data is! Map || data['truncated'] == true ||
                    data['finishReason'] == 'content_filter' ||
                    data['finishReason'] == 'length') {
                  streamTruncated = true;
                }
                break;

              default:
                final normalizedEvent = currentEvent.toLowerCase();
                if (normalizedEvent.contains('search')) {
                  onWebSearchActive?.call(_extractSearchActive(
                      data, !_isSearchFinishedEvent(normalizedEvent)));
                } else if (normalizedEvent.contains('reason')) {
                  final reasoning = _extractReasoningChunk(data);
                  if (reasoning != null) {
                    onfeatureReasoning?.call(reasoning);
                  }
                }
                break;
            }
          } catch (e) {
            if (currentEvent == 'tool_calls') malformedToolBatch = true;
            // A malformed tool frame invalidates the whole batch.
            if (kDebugMode) {
              debugPrint("[SSE] JSON parse error");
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
          } else if (finalContent.isNotEmpty) {
            onStreamDone?.call(true);
            completer.complete(finalContent.toString());
          } else {
            completer.completeError(ApiException(localizations.errorNetwork,
                code: 'CONNECTION_ERROR'));
          }
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          () async {
            if (pendingEventTasks.isNotEmpty) {
              await Future.wait(pendingEventTasks);
            }

            // Validate the entire batch before exposing any executable
            // call. A broken sibling or missing terminal event is fatal.
            final ids = <String>{};
            for (final item in toolCallBuffer.values) {
              final id = item['id'];
              final fn = item['function'];
              final args = fn['arguments'] as String;
              if (id is! String || id.trim().isEmpty || !ids.add(id) ||
                  !offered.contains(fn['name']) || args.length > 64000) {
                malformedToolBatch = true;
                break;
              }
              try {
                if (jsonDecode(args) is! Map) malformedToolBatch = true;
              } on FormatException {
                malformedToolBatch = true;
              }
            }
            final interrupted = ApiService.streamInterrupted(
              serverReportedTruncation: streamTruncated || malformedToolBatch,
              sawDoneEvent: sawDoneEvent,
            );
            onStreamDone?.call(interrupted);
            if (!interrupted && toolCallBuffer.isNotEmpty) {
              onToolCall?.call(toolCallBuffer.values.toList());
            }
            completer.complete(finalContent.toString());
          }();
        }
      },
      cancelOnError: true,
    );
  }
}
