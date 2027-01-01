part of '../api.dart';

extension _ApiServiceRequests on ApiService {
  Future<String> _requestsGetCharacterResponse({
    String? turnKey,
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
        throw ApiException(localizations.spaceUnavailable, code: 'ATTACHMENT_UNAVAILABLE');
      }
      userMessageContent.add(contentBlock);
    }
    if (userMessageContent.isNotEmpty) {
      messages.add({"role": "user", "content": userMessageContent});
    }

    return _getResponse(
      turnKey: turnKey,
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

  Future<String?> _requestsOptimizeImagePrompt(String userInput) async {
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
      debugPrint('[PromptOpt] Error');
    }
    return null;
  }

  Future<String?> _requestsGenerateChatTitle(
      String userInput, String systemPrompt, String criticalInstruction,
      {String? langCode, bool isRetry = false}) async {
    try {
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
        "purpose": "chat_title",
        "langCode": ?langCode,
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
        return result.isNotEmpty ? result : null;
      } else {
        debugPrint('[TitleGen] Warning: Generated title data was missing/empty!');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && !isRetry) {
        debugPrint(
            '[TitleGen] Warning: 401 Unauthorized detected! Refreshing token silently and retrying...');
        return generateChatTitle(userInput, systemPrompt, criticalInstruction,
            langCode: langCode, isRetry: true);
      } else {
        debugPrint('[TitleGen] DioException generating title');
      }
    } catch (e) {
      debugPrint('[TitleGen] Error generating title');
    }
    return null;
  }

  Future<String?> _requestsGetCreditRecoveryMessage({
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
      debugPrint('[CreditRecovery] Natural reply composition failed');
    }
    return null;
  }

  Future<List<String>?> _requestsExtractUserMemory(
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
        debugPrint('[MemoryExtraction] Response missing title field');
      }
    } catch (e) {
      debugPrint('[MemoryExtraction] Error extracting memory');
    }
    return null;
  }

  Future<String> _requestsGetOnlineModelResponse({
    String? turnKey,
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
    void Function(String)? onResponseModel,
    Function()? onServerFallback,
    required AppLocalizations localizations,
    required String langCode,
    bool useTools = true,
    List<Map<String, dynamic>> pluginTools = const [],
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
        throw ApiException(localizations.spaceUnavailable, code: 'ATTACHMENT_UNAVAILABLE');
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
    // Ordinary explicit searches need no client function schema. Keeping
    // unused tools here prevents hosted search and native grounding.
    bool hasDocument(Object? part) {
      final text = part is Map ? part['text'] : part;
      return text is String &&
          (text.contains('document_scope') || text.contains('[Attached:'));
    }
    final needsFunctions = !enableWebSearch || pluginTools.isNotEmpty ||
        messages.any((m) {
          if (m['role'] == 'tool' || m['tool_calls'] != null) return true;
          if (m['role'] != 'user') return false;
          final content = m['content'];
          return content is List ? content.any(hasDocument) : hasDocument(content);
        });
    final toolsJson = <Map<String, dynamic>>[
      if (useTools) ...pluginTools,
      if (useTools && needsFunctions)
        ...ToolRegistry.getLocalizedToolsJson(langCode, localizations),
    ];

    return _getResponse(
      turnKey: turnKey,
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
      onResponseModel: onResponseModel,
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
