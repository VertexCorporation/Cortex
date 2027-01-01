// lib/chat/services/api.dart

import 'dart:convert';
import 'dart:async';
import 'package:cortex/chat/services/chat_failure.dart';
import 'package:cortex/chat/services/tools.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/credits.dart' show formatRenewalRemaining;
import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

part 'api/events.dart';
part 'api/payloads.dart';
part 'api/transport.dart';
part 'api/requests.dart';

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

  int _cancelEpoch = 0;
  int get cancelEpoch => _cancelEpoch;

  void cancelRequests() {
    _cancelEpoch++;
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

  // --- Public Wrappers ---

  Future<String> getCharacterResponse({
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
  }) => _requestsGetCharacterResponse(
    turnKey: turnKey,
    userInput: userInput,
    context: context,
    characterId: characterId,
    isPremium: isPremium,
    baseModelId: baseModelId,
    source: source,
    attachmentPaths: attachmentPaths,
    enablefeatureReasoning: enablefeatureReasoning,
    onTextChunk: onTextChunk,
    onfeatureReasoning: onfeatureReasoning,
    onImageReceived: onImageReceived,
    onVideoReceived: onVideoReceived,
    onAudioReceived: onAudioReceived,
    onMediaGenerating: onMediaGenerating,
    onTitleReceived: onTitleReceived,
    localizations: localizations,
    flowMode: flowMode,
  );

  /// Silently generates a title for a new conversation using the backend's fast new title endpoint.
  Future<String?> optimizeImagePrompt(String userInput) =>
      _requestsOptimizeImagePrompt(userInput);

  Future<String?> generateChatTitle(
      String userInput, String systemPrompt, String criticalInstruction,
      {String? langCode, bool isRetry = false}) => _requestsGenerateChatTitle(
    userInput,
    systemPrompt,
    criticalInstruction,
    langCode: langCode,
    isRetry: isRetry,
  );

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
  }) => _requestsGetCreditRecoveryMessage(
    failedUserText: failedUserText,
    operation: operation,
    code: code,
    spendable: spendable,
    debtFloor: debtFloor,
    access: access,
    tier: tier,
    renewalRemaining: renewalRemaining,
    langCode: langCode,
  );

  /// Extracts user memory facts from a user message in the background.
  Future<List<String>?> extractUserMemory(
      String userInput, String langCode) =>
      _requestsExtractUserMemory(userInput, langCode);

  Future<String> getOnlineModelResponse({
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
  }) => _requestsGetOnlineModelResponse(
    turnKey: turnKey,
    modelId: modelId,
    isPremium: isPremium,
    userInput: userInput,
    context: context,
    source: source,
    attachmentPaths: attachmentPaths,
    enablefeatureReasoning: enablefeatureReasoning,
    enableRag: enableRag,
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
    localizations: localizations,
    langCode: langCode,
    useTools: useTools,
    pluginTools: pluginTools,
    enableWebSearch: enableWebSearch,
    generationTarget: generationTarget,
    isRetry: isRetry,
    customInstruction: customInstruction,
    userMemory: userMemory,
    characterRole: characterRole,
    voiceMode: voiceMode,
    featureMode: featureMode,
    flowMode: flowMode,
  );
}
