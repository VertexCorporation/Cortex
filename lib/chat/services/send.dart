import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/flux.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/plugins/client.dart';
import 'package:cortex/plugins/model.dart' show Plugin, PluginCatalog;
import 'package:cortex/plugins/turn.dart';
import 'package:cortex/settings/preferences.dart';
// lib/chat/services/send.dart

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:cortex/analytics/service.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/api.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/chat/services/background.dart';
import 'package:cortex/chat/services/context.dart';
import 'package:cortex/chat/services/moderator.dart';
import 'package:cortex/chat/services/offline.dart';
import 'package:cortex/chat/services/scroll.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/chat/services/title.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/chat/services/voice_health.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/notifications/extrovert.dart';
import 'package:cortex/tasks/exam_reminder.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../library/backend/data/entity.dart';
import '../../library/backend/data/service.dart';
import '../../library/providers/local.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/chat/screen/widgets/bottom/guest.dart';

import '../messages/messages.dart';

import 'package:cortex/chat/providers/memory.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/chat/services/pii_filter.dart';
import 'package:cortex/rag/chat.dart';

import 'tools.dart';
import 'flow.dart';
import 'send/media.dart';
import 'send/circuit.dart';
import 'send/saver.dart';
import 'send/notify.dart';

import 'send/background_writer.dart';
import 'send/character_router.dart';
import 'send/policies.dart';
import 'send/prompt_rules.dart';
import 'send/retry_policy.dart';
import 'send/tool_output.dart';

export 'send/policies.dart';

part 'send/generated_media.dart';
part 'send/recovery.dart';
part 'send/server_turn.dart';

/// Service responsible for sending messages. It orchestrates interactions between providers and other services.
class SendService {
  final ConversationProvider _conversationProvider;
  final InputProvider _inputProvider;
  final ApiService _apiService;
  final ContextService _contextService;
  final ScrollService _scrollService;
  final OfflineService _offlineService;
  final Uuid _uuid = const Uuid();
  final ModelService _modelService;
  late final CharacterRouter _characterRouter = CharacterRouter(_modelService);
  late final BackgroundWriter _backgroundWriter =
      BackgroundWriter(_backgroundTaskService);
  final VoiceService _voiceService;
  final UserMemoryProvider _userMemoryProvider;
  final BackgroundTaskService _backgroundTaskService;
  final RagChatService _ragChat;
  late final MediaRouter _mediaRouter;
  final CircuitBreaker _circuitBreaker = CircuitBreaker();

  /// Track which conversations are currently sending.
  /// Replaces the old single boolean `_isSending`.
  final Set<String> _activeSendConversations = {};

  // PERF: Stateless moderator — create once, reuse on every offline send.
  final OfflineModeratorService _offlineModerator = OfflineModeratorService();

  Timer? _retryTimer;

  SendService({
    required ChatSessionProvider sessionProvider,
    required this._conversationProvider,
    required this._inputProvider,
    required this._apiService,
    required this._contextService,
    required this._scrollService,
    required this._offlineService,
    required this._modelService,
    required this._voiceService,
    required this._userMemoryProvider,
    required this._backgroundTaskService,
    required this._ragChat,
  }) {
    _mediaRouter = MediaRouter(_modelService);
  }

  /// Returns true if the given conversation is the one currently being viewed.
  bool _isConversationActive(String convId) {
    return _conversationProvider.conversationID == convId;
  }

  /// Main entry point to send a message.
  Future<bool> sendMessage({
    required BuildContext context,
    required AppLocalizations localizations,
    required String messageText,
    List<Plugin> selectedPlugins = const [],
    bool isRegenerate = false,
    Message? retryUserMessage,
    int? regenerateAiIndex,
    String? overrideModelId,
    bool isHidden = false,
    bool flowMode = false,
    String? flowParticipant,
    bool flowParticipantTurn = false,
    // CONTINUATION MODE: resume a server-reported truncated response
    // (`isIncomplete`). No new user text is sent; the response loop keeps
    // the partial answer in context and appends a continuation instruction,
    // and the streamed remainder appends to the SAME message.
    bool isContinue = false,
  }) async {
    final sessionProvider = context.read<ChatSessionProvider>();
    final flux = sessionProvider.isFluxMode;
    final notificationOwner = FirebaseAuth.instance.currentUser?.uid;
    final retryPlugins = retryUserMessage?.retryPlugins ??
        (selectedPlugins.isEmpty ? null : jsonEncode({
          for (final p in selectedPlugins) p.slug: {'account':p.account, 'name':p.name},
        }));
    final pluginOwner = retryPlugins == null ? null : PluginClient.signedIn;
    final cancelEpoch = _apiService.cancelEpoch;

    // [VoiceLoop] boundary evidence (debug-only): the committed voice turn
    // reached SendService. Gated on the live voice/flow flags so ordinary
    // typed chats never log through this path.
    if (kDebugMode &&
        (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive)) {
      VoiceTelemetry.mark('SendService invoked');
      debugPrint(
        '[VoiceLoop] SendService.sendMessage hidden=$isHidden flow=$flowMode',
      );
    }

    // -----------------------------------------------------------------------
    // 0. CROSS-CONVERSATION ISOLATION (offline)
    // -----------------------------------------------------------------------
    // If an on-device generation is still decoding for a conversation the
    // user has ALREADY LEFT (the native llama stream keeps running until it
    // is stopped), its tokens would pass the single, conversation-blind
    // `isWaitingForResponse` guard the moment THIS exchange starts waiting —
    // i.e. the new chat would absorb another chat's tokens and its terminal
    // completion. Stop any live native stream BEFORE this exchange exists so
    // that can never happen. Harmless no-op when the stream is idle or the
    // platform has no native handler (guarded by the loaded flag).
    if (sessionProvider.isLocalModelLoaded) {
      // The stop REQUEST is dispatched synchronously at invoke time (the
      // platform message is out before the next line runs); awaiting its
      // response is unnecessary — OfflineService tears any live stream
      // down again, with a bounded ack wait, right before the actual
      // native generation. `unawaited` keeps the BuildContext use below
      // synchronous-only.
      unawaited(_offlineService.stopGeneration());
    }

    // -----------------------------------------------------------------------
    // 1. PREPARE CONTENT
    // -----------------------------------------------------------------------

    final String text = messageText.trim();
    final String displayText = text;
    List<String> currentAttachmentPaths = [];

    final startingConversation = _conversationProvider.conversationID;
    final activeMode = retryUserMessage == null
        ? _inputProvider.featureMode
        : ChatInputMode.values.firstWhere(
            (mode) => mode.name == retryUserMessage.inputMode,
            orElse: () => ChatInputMode.none,
          );
    if (retryUserMessage != null) {
      currentAttachmentPaths = List.of(retryUserMessage.attachmentPaths);
    } else if (isRegenerate) {
      final messages = _conversationProvider.messages;
      final lastUserMessage = messages.reversed.firstWhere(
        (m) => m.isUserMessage,
        orElse: () => Message(text: '', isUserMessage: true),
      );
      // Continuation re-uses the ORIGINAL turn's attachments already in
      // history — re-attaching them to the continuation instruction would
      // double-send the media blocks.
      currentAttachmentPaths = isContinue
          ? []
          : List.from(lastUserMessage.attachmentPaths);
    } else {
      // Use the class member _inputProvider or the local one.
      // Since we injected it, _inputProvider is safe.
      currentAttachmentPaths = _inputProvider.attachments
          .map((a) => a.file.path)
          .toList();
    }

    // A continuation carries no new user text by design — the response loop
    // appends the continuation instruction itself.
    if (text.isEmpty &&
        currentAttachmentPaths.isEmpty &&
        !isContinue &&
        !flowParticipantTurn) {
      return false;
    }

    // _isSending guard replaced by per-conversation tracking below.

    // Declare target state outside try so catch/finally can clean up the
    // exact conversation that launched this request.
    String? targetConvId;
    int? targetAiMessageIndex;
    String? targetModelIdForSend;
    bool targetIsServerSide = false;

    // Generation lane ('image' | 'video' | 'audio') and conversation
    // language, hoisted for the same reason: the catch reads them as the
    // credit-recovery context when Fulcrum refuses the request with a
    // insufficient-credit typed error.
    String? generationTarget;
    String? langCode;

    // Only a new, persisted, attachment-only conversation needs an SSE
    // title. Text titles use the separate endpoint so short streams cannot
    // close before the title arrives.
    Future<void> Function(String)? receiveMediaTitle;
    try {
      // -----------------------------------------------------------------------
      // 2. FEATURE MODES (Study, Quiz, etc.)
      // -----------------------------------------------------------------------
      final bool enableThinkingMode =
          activeMode == ChatInputMode.featureReasoning;
      String textForApi = text;
      if (isContinue) {
        // CONTINUATION INSTRUCTION (model-facing, fixed English): the partial
        // answer is already in context (appended manually by the response
        // loop); this turn only instructs the resume.
        textForApi = "Continue your previous response exactly where it stopped. Resume mid-sentence without repeating any earlier text, and finish the response.";
      }

      // Generation feature modes (Create Image/Video/Audio) do NOT modify
      // the text on the client. Only a generation key is sent to the server,
      // which routes directly to the matching model group and prepends the
      // canonical prefix itself (see Fulcrum's gateway/router).
      // Hoisted above the try (see the target state block) so the catch can
      // tell which operation the refused request was attempting.
      generationTarget = switch (activeMode) {
        ChatInputMode.imageGeneration => 'image',
        ChatInputMode.videoGeneration => 'video',
        ChatInputMode.audioGeneration => 'audio',
        ChatInputMode.musicGeneration => 'music',
        _ => null,
      };

      // -----------------------------------------------------------------------
      // 3. MODEL RESOLUTION
      // -----------------------------------------------------------------------
      String? apiModelIdForSend;
      String errorMessage = localizations.errorNoModelsAvailable;

      final localState = context.read<ModelLocalStateProvider>();
      // Hoisted like generationTarget: the credit-recovery prompt needs the
      // conversation's language when the lightweight model composes the
      // natural refusal acknowledgment.
      langCode = Localizations.localeOf(context).languageCode;
      // Read before the await below; the context must not be touched across it.
      final creditsManager = context.read<CreditsManager>();
      var originalUiModelId =
          overrideModelId ??
          (sessionProvider.isDynamicChat
              ? 'cortex/auto'
              : sessionProvider.modelId) ??
          'cortex/auto';

      if (overrideModelId != null && overrideModelId.isNotEmpty) {
        apiModelIdForSend = overrideModelId;
      } else if (sessionProvider.isDynamicChat) {
        apiModelIdForSend = 'cortex/auto';
      } else {
        apiModelIdForSend = sessionProvider.modelId;
      }

      // Under the unified credit engine, model choice belongs to the `full`
      // access band — but ONLY for SERVER-SIDE selections. Credit
      // restrictions ration paid cloud inference; they never apply to local
      // inference. An installed OFFLINE model keeps executing on-device at
      // ANY balance, even at the debt floor: it consumes no Fulcrum credits
      // and — privacy critically — its prompt must stay completely local
      // instead of silently shipping to Cortex through Dynamic Chat (remote
      // TitleGen below is the single connectivity-gated exception, and it
      // only ever shares the first message as a short title prompt). The
      // gateway enforces the same rule for online models, so applying it
      // here too keeps the message labelled with the model that actually
      // answered it.
      //
      // The session's preferred model is left alone on purpose — when the
      // allowance renews tomorrow the user gets it back without having to pick
      // it again.
      final bool selectedModelIsServerSide = Utils.isServerSideModel(
        apiModelIdForSend,
        langCode: langCode,
        modelService: _modelService,
      );
      // Only local variants and optional remote title generation need
      // a reachability hint. Cloud chat uses the gateway's actual response.
      if (retryUserMessage != null && retryPlugins != null) {
        if (pluginOwner == null) {
          throw ApiException(localizations.errorUserNotAuthenticated, code: 'NO_USER');
        }
        final catalog = PluginCatalog(PluginClient(pluginOwner), langCode);
        try {
          await catalog.refreshAccounts();
          final expected = jsonDecode(retryPlugins) as Map<String, dynamic>;
          selectedPlugins = catalog.installed.values.where((p) =>
              p.connected && (expected[p.slug] is Map ? expected[p.slug]['account'] : expected[p.slug]) == p.account && p.permission != 'off').toList();
          if (selectedPlugins.length != expected.length) {
            throw ApiException(localizations.pluginsPermission, code: 'PERMISSION_DENIED');
          }
        } finally {
          catalog.dispose();
        }
      }
      final hasVisualContent = (await Future.wait(
        currentAttachmentPaths.map(Utils.isImageAttachmentPath),
      )).contains(true);
      final hasInternet = selectedModelIsServerSide ||
          await InternetConnection().hasInternetAccess;
      if (_conversationProvider.conversationID != startingConversation ||
          !context.mounted ||
          (retryUserMessage != null &&
              !_conversationProvider.messages.contains(retryUserMessage))) {
        return false;
      }
      if (startingConversation != null &&
          _activeSendConversations.contains(startingConversation)) {
        return false;
      }
      if (lowCreditsForcesDynamicChat(
        canChooseModel: creditsManager.canChooseModel,
        selectedModelIsServerSide: selectedModelIsServerSide,
      )) {
        apiModelIdForSend = 'cortex/auto';
        originalUiModelId = 'cortex/auto';
      } else if (!creditsManager.canChooseModel) {
        debugPrint(
          "[SendService] Credits below the full band; local model '$apiModelIdForSend' stays on-device — offline inference is never credit-gated and never falls back to cortex/auto.",
        );
      }

      if (activeMode == ChatInputMode.musicGeneration ||
          activeMode == ChatInputMode.videoGeneration) {
        // Keep history multimodal. Fulcrum selects the model after it has
        // resolved the number of images in this or the previous turn.
        apiModelIdForSend = 'cortex/auto';
      } else {
        final intentResolvedModelId = _mediaRouter.resolveAttachmentIntentModelId(
          currentModelId: apiModelIdForSend ?? 'cortex/auto',
          text: text,
          attachments: currentAttachmentPaths,
          langCode: langCode,
          isUserSubscribed: sessionProvider.isUserSubscribed,
        );
        if (intentResolvedModelId != null) {
          apiModelIdForSend = intentResolvedModelId;
        }
      }

      // Smart Selection Logic
      if (activeMode != ChatInputMode.musicGeneration &&
          apiModelIdForSend != null &&
          apiModelIdForSend != 'cortex/auto') {
        final ModelEntity entity = _modelService.getPreciseModelData(
          apiModelIdForSend,
          langCode: langCode,
        );

        if (hasVisualContent && entity.category == 'chat' &&
            (entity.variants == null || entity.variants!.isEmpty) &&
            entity.modalities['image'] != true) {
          throw ApiException(localizations.visionUnavailable, code: 'VISION_UNAVAILABLE');
        }
        if (entity.variants != null && entity.variants!.isNotEmpty) {
          final List<dynamic> variants = entity.variants!.values.toList();

          List<dynamic> getPreferredCandidates(List<dynamic> sourceList) {
            final filtered = sourceList.where((v) {
              final String vid = v['id'].toString().toLowerCase();
              final String vTier =
                  v['tier']?.toString().toLowerCase() ?? 'free';
              return !vid.contains('guard') && vTier != 'premium';
            }).toList();
            return filtered.isNotEmpty ? filtered : sourceList;
          }

          final bool mustRunOffline =
              (entity.type == 'offline') ||
              (!hasInternet && !entity.isServerSide);

          if (mustRunOffline) {
            final downloadedVariants = variants
                .where((v) => localState.downloadCompleted[v['id']] == true)
                .toList();

            if (downloadedVariants.isEmpty) {
              errorMessage = localizations.errorNoModelsAvailable;
              apiModelIdForSend = null;
            } else {
              if (hasVisualContent) {
                final visionModel = downloadedVariants.firstWhere(
                  (v) => (v['modalities']?['image'] == true),
                  orElse: () => null,
                );
                if (visionModel == null) {
                  throw ApiException(localizations.visionUnavailable, code: 'VISION_UNAVAILABLE');
                }
                apiModelIdForSend = visionModel['id'];
              } else {
                apiModelIdForSend = getPreferredCandidates(downloadedVariants)
                    .first['id'];
              }
            }
          } else {
            // Online Variants
            if (hasVisualContent) {
              final visionModel = variants.firstWhere(
                (v) => (v['modalities']?['image'] == true),
                orElse: () => null,
              );
              if (visionModel == null) {
                throw ApiException(localizations.visionUnavailable, code: 'VISION_UNAVAILABLE');
              }
              apiModelIdForSend = visionModel['id'];
            } else {
              apiModelIdForSend = getPreferredCandidates(variants).first['id'];
            }
          }
        }
      }

      // =======================================================================
      // INTERCEPT MEDIA EDITING BOTS WITH MISSING MEDIA
      // =======================================================================
      if (activeMode != ChatInputMode.musicGeneration &&
          apiModelIdForSend != null &&
          apiModelIdForSend != 'cortex/auto') {
        final ModelEntity entity = _modelService.getPreciseModelData(
          apiModelIdForSend,
          langCode: langCode,
        );
        final String cat = entity.category;

        final bool demandsImage =
            cat == 'image' && entity.modalities['image'] == true;
        final bool demandsVideo =
            cat == 'video' && entity.modalities['video'] == true;
        final bool demandsAudio =
            cat == 'audio' && entity.modalities['audio'] == true;

        if ((demandsImage || demandsVideo || demandsAudio) &&
            currentAttachmentPaths.isEmpty) {
          // Route the request gracefully back to a text LLM so it can answer properly
          apiModelIdForSend = "cortex/auto";
        }
      }

      if (apiModelIdForSend == null) {
        throw ApiException(errorMessage);
      }

      if (apiModelIdForSend == 'dynamic') {
        apiModelIdForSend = 'cortex/auto';
      }

      // Circuit breaker: skip models that have repeatedly failed this session
      if (apiModelIdForSend != 'cortex/auto' &&
          _circuitBreaker.isFailed(apiModelIdForSend)) {
        if (activeMode == ChatInputMode.musicGeneration) {
          throw ApiException(
            localizations.musicGenerationUnavailable,
            code: 'MUSIC_MODEL_UNAVAILABLE',
          );
        }
        debugPrint(
          "SendService: Circuit breaker triggered for '$apiModelIdForSend'. Skipping to cortex/auto.",
        );
        apiModelIdForSend = 'cortex/auto';
      }

      targetModelIdForSend = apiModelIdForSend;

      final isAutoRouter = apiModelIdForSend == 'cortex/auto';
      final isServerSide =
          isAutoRouter ||
          Utils.isServerSideModel(
            apiModelIdForSend,
            langCode: langCode,
            modelService: _modelService,
          );
      targetIsServerSide = isServerSide;

      final selectedModelForSnapshot = _modelService.getPreciseModelData(
        originalUiModelId,
        langCode: langCode,
      );
      final modelTitleForStorage = selectedModelForSnapshot.displayTitle;
      final modelImagePathForStorage = _modelService.getModelImagePath(
        selectedModelForSnapshot,
      );

      // Reachability probes can fail while Fulcrum is available. Use the
      // actual request to distinguish HTTP errors from a lost connection.
      // Optimistic UI Message
      final userMessage = Message(
        id: retryUserMessage?.id ?? _uuid.v4(),
        text: displayText,
        inputMode: activeMode.name,
        retryPlugins: retryPlugins,
        isUserMessage: true,
        attachmentPaths: currentAttachmentPaths,
        isAttachmentUploading: currentAttachmentPaths.isNotEmpty,
        model: originalUiModelId,
        isVisible: !isHidden,
      );

      // Determine conversation ID for this send operation.
      // This is critical for background task tracking.
      targetConvId = _conversationProvider.conversationID;

      // Autonomous Flow turns are assistant-only continuations. A blank chat
      // still follows normal lazy creation: Flow cannot create an empty chat
      // without a committed user turn.
      if (flowParticipantTurn && targetConvId == null) {
        debugPrint('[SendService] Dropping Flow turn without a conversation.');
        return false;
      }

      int aiMessageIndex = -1;
      if (isRegenerate && regenerateAiIndex != null) {
        aiMessageIndex = regenerateAiIndex;
      } else if (!flowParticipantTurn) {
        if (targetConvId == null) {
          final newConvId = chatId(_uuid.v4(),flux:flux);
          targetConvId = newConvId;
          final defaultTitle = initialChatTitle(displayText);
          final modelForStorage = originalUiModelId;

          if (flux || (isHidden && !flowParticipantTurn)) {
            _conversationProvider.startEphemeralSession(
              newConvId,
              modelForStorage,
              userMessage,
              title: isHidden ? localizations.flowMode : null,
            );
          } else {
            await _conversationProvider.startNewConversationSession(
              newConvId,
              defaultTitle,
              modelForStorage,
              userMessage,
              modelTitleForStorage: modelTitleForStorage,
              modelImagePathForStorage: modelImagePathForStorage,
            );

            Future<void> applyTitle(String title) async {
              final cleanTitle = generatedChatTitle(title);
              if (cleanTitle.isEmpty) return;
              final persisted = await ChatStorageService.renameConversation(
                newConvId,
                cleanTitle,
                source: text.isEmpty ? 'titlegen_sse' : 'titlegen',
                expectedCurrentTitle: defaultTitle,
              );
              if (persisted != null &&
                  _conversationProvider.conversationID == newConvId) {
                _conversationProvider.updateConversationTitle(persisted);
              }
            }

            if (text.isEmpty && currentAttachmentPaths.isNotEmpty) {
              receiveMediaTitle = applyTitle;
            } else if (text.isNotEmpty &&
                shouldGenerateTitleRemotely(
                  isServerSide: isServerSide,
                  hasInternet: hasInternet,
                )) {
              // A connected on-device chat shares only a bounded first
              // message for its title. Never wait for it to send the chat.
              unawaited(
                _apiService
                    .generateChatTitle(
                      text.characters.take(2000).toString(),
                      'You are a chat title generator. Use up to six words in the language of the user message.',
                      'Return the plain title only. No markdown, quotes or explanation.',
                      langCode: langCode,
                    )
                    .then((title) async {
                      if (title != null) await applyTitle(title);
                    })
                    .catchError((Object error) {
                      debugPrint('[TitleGen] Keeping the initial title.');
                    }),
              );
            }
          }
        } else {
          _conversationProvider.appendMessageToConversation(userMessage);
        }
        aiMessageIndex = _conversationProvider.messages.length - 1;
        // [VoiceLoop] boundary evidence (debug-only): the user bubble exists
        // in the conversation — the boundary right before the AI request.
        if (kDebugMode &&
            (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive)) {
          debugPrint('[SendService] user message inserted');
        }
      }

      if (flowParticipantTurn) {
        aiMessageIndex = _conversationProvider.appendAssistantThinking(
          model: apiModelIdForSend,
          flowParticipant: flowParticipant ?? FlowParticipant.blue.key,
        );
      } else if (flowParticipant != null &&
          aiMessageIndex >= 0 &&
          aiMessageIndex < _conversationProvider.messages.length) {
        // The thinking placeholder represents the assistant response, so its
        // model and participant metadata must be attached before streaming.
        final placeholder = _conversationProvider.messages[aiMessageIndex];
        _conversationProvider.updateMessageAtIndex(
          aiMessageIndex,
          placeholder.copyWith(
            model: apiModelIdForSend,
            flowParticipant: flowParticipant,
          ),
        );
      }
      targetAiMessageIndex = aiMessageIndex;

      if (targetConvId != null) _activeSendConversations.add(targetConvId);
      if (targetConvId != null && isServerSide) {
        _backgroundTaskService.markActive(targetConvId);
      }

      if (retryUserMessage == null && !isRegenerate) {
        _inputProvider.clearAttachments();
      }

      final ownerGeneration = _userMemoryProvider.generation;
      final originChat = targetConvId;
      // 🚀 ASYNC AI MEMORY EXTRACTION
      if (!isFluxId(originChat) && isServerSide &&
          _userMemoryProvider.ready &&
          _userMemoryProvider.automatic &&
          text.isNotEmpty &&
          !isHidden &&
          isMemoryWorthy(text) &&
          // FIREWALL: an injection payload must never become a persistent
          // memory that is re-injected into every future request.
          PromptFirewall.inspect(text).action == FirewallAction.allow) {
        debugPrint("[SendService] Triggering Memory Extraction...");
        _apiService
            .extractUserMemory(text, langCode)
            .then((facts) async {
              if (facts != null && facts.isNotEmpty) {
                bool memoryAdded = false;
                for (final fact in facts) {
                  if (PromptFirewall.inspect(fact).action !=
                      FirewallAction.allow) {
                    continue;
                  }
                  if (!_userMemoryProvider.memoryList.contains(fact)) {
                    if (ownerGeneration != _userMemoryProvider.generation ||
                        !_userMemoryProvider.automatic) {
                      return;
                    }
                    await _userMemoryProvider.addMemory(
                      fact,
                      source: 'chat',
                      chat: originChat,
                    );
                    memoryAdded = true;
                  }
                }
                if (memoryAdded && context.mounted) {
                  IntrovertNotificationService.show(
                    context,
                    langCode == 'tr' ? 'Hafıza güncellendi' : 'Memory updated',
                    type: NotificationType.memoryUpdated,
                  );
                }
              }
            })
            .catchError((e) {
              debugPrint("MemoryExtraction error");
            });
      }

      // -----------------------------------------------------------------------
      // 5. EXECUTION ROUTING
      // -----------------------------------------------------------------------

      // MEDIA REQUEST INSTRUMENTATION (safe metadata only — never content).
      // Mirrors the server's [MEDIA] log so any media failure can be traced
      // end-to-end: what the client attached, which model was pinned, whether
      // the pin was manual or dynamic, and where execution went.
      debugPrint(
        '[MediaTrace] attachments: image='
        '${currentAttachmentPaths.where(_mediaRouter.isImageFile).length} '
        'video=${currentAttachmentPaths.where(_mediaRouter.isVideoFile).length} '
        'audio=${currentAttachmentPaths.where(_mediaRouter.isAudioFile).length} | '
        'pinnedModel=$apiModelIdForSend '
        '(${isAutoRouter ? 'dynamic' : 'manual'}) | '
        'serverSide=$isServerSide | generationTarget=$generationTarget',
      );

      // PROMPT FIREWALL: every model (offline and online) is shielded from
      // jailbreak / prompt-injection payloads. A blocked turn never reaches
      // a model; the fixed continuation instruction is trusted client text.
      // The window of recent user turns catches an attack split across
      // several messages.
      final FirewallVerdict firewallVerdict = isContinue
          ? FirewallVerdict.clean
          : PromptFirewall.inspectConversation(
              recentUserTurnsBefore(_conversationProvider.messages, text),
              text,
            );
      if (firewallVerdict.action != FirewallAction.allow) {
        // Signal ids and score only — never message contents.
        debugPrint('[PromptFirewall] request checked');
      }
      if (firewallVerdict.isBlocked) {
        throw ApiException(
          localizations.errorPromptFlagged,
          code: 'PROMPT_FIREWALL_BLOCKED',
        );
      }

      if (!isServerSide) {
        // Offline Flow
        if (_offlineModerator.isPromptAcceptable(textForApi)) {
          await _offlineService.sendMessage(
            textForApi,
            currentAttachmentPaths.firstOrNull,
            activeMode,
            currentAttachmentPaths,
            _inputProvider.ragEnabled,
            _inputProvider.ragDocumentIds,
            targetConvId,
            localizations.requestFailed,
          );
        } else {
          throw ApiException(localizations.errorPromptFlagged);
        }
      } else {
        // Server Flow (with Tool Loop & featureReasoning)
        final String convId = targetConvId!;
        final pluginTurn =
            pluginOwner == null ||
                (isRegenerate && retryUserMessage == null) ||
                isContinue ||
                flowMode ||
                isHidden ||
                _inputProvider.isVoiceModeActive
            ? null
            : PluginTurn(
                PluginClient(pluginOwner),
                selectedPlugins,
                () =>
                    context.mounted &&
                    !_isAppInBackground() &&
                    _apiService.cancelEpoch == cancelEpoch &&
                    _isConversationActive(convId) &&
                    _conversationProvider.isWaitingForResponse &&
                    !_conversationProvider.wasResponseStopped &&
                    !_inputProvider.isVoiceModeActive &&
                    !_voiceService.isFlowActive,
                (plugin, tool, args, active) =>
                    confirmPluginAction(context, plugin, tool, args, active, uid: pluginOwner),
              );
        final String preFallbackModelId = apiModelIdForSend;
        int attempt = 0;
        bool success = false;
        String? dynamicFallbackNotice;
        bool hasTriedDynamicServerFallback =
            apiModelIdForSend == 'cortex/auto' ||
            apiModelIdForSend == 'dynamic';
        final triedMediaFallbackIds = <String>{apiModelIdForSend};

        // "Continue generating": the kept partial is part of THIS turn's
        // final text. Seed the background buffer with it so a completion
        // that finishes in the background persists partial + continuation
        // (the buffer is the source of truth for background finalization).
        if (isContinue) {
          final keptPartial =
              _conversationProvider.messages[aiMessageIndex].text;
          if (keptPartial.isNotEmpty) {
            _backgroundTaskService.seedBuffer(convId, keptPartial);
          }
        }

        Future<void> switchToDynamicFallback({
          String? notice,
          Object? reason,
        }) async {
          // A generation request must never silently become a text chat. Apart
          // from confusing users, that fallback made failed image requests
          // look like the model was refusing to create the image. Keep the
          // provider error visible so the failed generation can be diagnosed.
          if (generationTarget != null) {
            throw reason ??
                ApiException(
                  localizations.requestFailed,
                  code: 'MEDIA_GENERATION_FAILED',
                );
          }

          // An audio fallback may be TTS or sound effects. Preserve the
          // music contract and show the provider error rather than substitute.
          if (activeMode == ChatInputMode.musicGeneration) {
            throw reason ??
                ApiException(
                  localizations.musicGenerationUnavailable,
                  code: 'MUSIC_MODEL_UNAVAILABLE',
                );
          }
          debugPrint(
            "SendService: Server fallback triggered. Model '${apiModelIdForSend ?? 'unknown'}' failed${reason == null ? '' : ' ($reason)'}. Retrying with dynamic chat...",
          );

          dynamicFallbackNotice = notice;
          apiModelIdForSend = 'cortex/auto';
          targetModelIdForSend = apiModelIdForSend;
          attempt = 0;
          hasTriedDynamicServerFallback = true;

          _clearPendingMediaState(convId, aiMessageIndex);

          if (isContinue) {
            // "Continue generating": keep the partial — the retry loop re-reads
            // it as the assistant turn and the seeded background buffer keeps
            // it in the finalization source. Only relabel the bubble so the
            // model attribution matches the dynamic answer's source.
            if (_isConversationActive(convId)) {
              final currentMsg = _conversationProvider.messages[aiMessageIndex];
              _conversationProvider.updateMessageAtIndex(
                aiMessageIndex,
                currentMsg.copyWith(model: 'cortex/auto'),
              );
            }
          } else {
            _backgroundTaskService.resetBuffer(convId);
            if (_isConversationActive(convId)) {
              _conversationProvider.fadeOutMessage(aiMessageIndex);
              await _delayed(const Duration(milliseconds: 300));
              _conversationProvider.prepareForRegeneration(
                aiMessageIndex,
                'cortex/auto',
              );
            }
          }
          await _delayed(const Duration(milliseconds: 100));
        }

        while (attempt < 3 && !success) {
          attempt++;
          try {
            final requestText = dynamicFallbackNotice == null
                ? textForApi
                : "$dynamicFallbackNotice\n\n$textForApi";
            await _sendServerSideMessageWithLoop(
              turnId: userMessage.id!,
              initialText: requestText,
              pluginTurn: pluginTurn,
              pluginCancelEpoch: cancelEpoch,
              modelId: apiModelIdForSend!,
              attachments: currentAttachmentPaths,
              localizations: localizations,
              aiMessageIndex: aiMessageIndex,
              langCode: langCode,
              enableThinkingMode: enableThinkingMode,
              targetConvId: convId,
              generationTarget: generationTarget,
              flowParticipant: flowParticipant,
              onTitleReceived: attempt == 1 ? receiveMediaTitle : null,
              activeMode: activeMode,
              flowMode: flowMode,
              isContinue: isContinue,
              continuationPartial: isContinue
                  ? _conversationProvider.messages[aiMessageIndex].text
                  : null,
              hardenUserTurn: firewallVerdict.needsHardening,
              assistantOnly: flowParticipantTurn,
            );
            success = true;
          } catch (e) {
            if (e is UserCancelledException) rethrow;
            if (pluginTurn?.started == true) {
              throw ApiException(
                langCode == 'tr'
                    ? 'Eklenti yanıtı tamamlanamadı. Tekrar denemeden önce bağlı uygulamadaki sonucu kontrol et.'
                    : 'The plugin response was interrupted. Check the connected app before trying again.',
                code: 'PLUGIN_ACTION_STARTED',
              );
            }
            if (!canRepeatSend(
              e,
              hasAttachments: currentAttachmentPaths.isNotEmpty,
              isExplicitRetry: retryUserMessage != null,
            )) {
              rethrow;
            }
            if (e is ApiException && e.code == 'EMPTY_RESPONSE') {
              if (generationTarget != null || currentAttachmentPaths.isNotEmpty) {
                rethrow;
              }
              if (attempt >= 3) {
                if (!hasTriedDynamicServerFallback &&
                    shouldFallbackServerErrorToDynamic(e, apiModelIdForSend)) {
                  await switchToDynamicFallback(reason: e);
                  continue;
                }
                rethrow;
              }
              debugPrint(
                "SendService: Empty response detected, retrying attempt $attempt...",
              );
              // Reset every live copy before retrying. The background buffer is
              // the source of truth even while the chat is foregrounded.
              // "Continue generating" retries keep the partial: the buffer is
              // seeded with it and the loop re-reads it as the assistant turn.
              if (!isContinue) {
                _backgroundTaskService.resetBuffer(convId);
                if (_isConversationActive(convId)) {
                  final currentMsg =
                      _conversationProvider.messages[aiMessageIndex];
                  _conversationProvider.updateMessageAtIndex(
                    aiMessageIndex,
                    currentMsg.copyWith(text: ""),
                  );
                }
              }
              await _delayed(const Duration(milliseconds: 500));
            } else if (e is ApiException && (e.code ?? '').startsWith('FAL_')) {
              final failedModelId = apiModelIdForSend ?? 'cortex/auto';
              final failedModel = _modelService.getPreciseModelData(
                failedModelId,
                langCode: langCode,
              );
              final hasImageAttachment = currentAttachmentPaths.any(
                _mediaRouter.isImageFile,
              );
              final canRetryImageToImage =
                  hasImageAttachment &&
                  _mediaRouter.isFalMediaModel(failedModel, 'image') &&
                  failedModel.modalities['image'] != true;
              final imageToImageFallback = canRetryImageToImage
                  ? _mediaRouter.findFalMediaModel(
                      langCode: langCode,
                      isUserSubscribed: sessionProvider.isUserSubscribed,
                      outputType: 'image',
                      requiredInputType: 'image',
                      excludeIds: triedMediaFallbackIds,
                    )
                  : null;

              if (imageToImageFallback != null) {
                debugPrint(
                  "SendService: FAL text-to-image failed (${e.code}). Retrying with image-to-image model '${imageToImageFallback.id}'.",
                );

                apiModelIdForSend = imageToImageFallback.id;
                targetModelIdForSend = apiModelIdForSend;
                triedMediaFallbackIds.add(imageToImageFallback.id);
                attempt = 0;
                dynamicFallbackNotice = null;

                _backgroundTaskService.resetBuffer(convId);
                _clearPendingMediaState(convId, aiMessageIndex);

                if (_isConversationActive(convId)) {
                  _conversationProvider.fadeOutMessage(aiMessageIndex);
                  await _delayed(const Duration(milliseconds: 300));
                  _conversationProvider.prepareForRegeneration(
                    aiMessageIndex,
                    imageToImageFallback.id,
                  );
                }
                await _delayed(const Duration(milliseconds: 100));
                continue;
              }

              if (hasTriedDynamicServerFallback &&
                  (apiModelIdForSend == 'cortex/auto' ||
                      apiModelIdForSend == 'dynamic')) {
                rethrow;
              }

              debugPrint(
                "SendService: FAL error detected (${e.code}). Falling back to dynamic chat with localized notice...",
              );

              await switchToDynamicFallback(
                notice: _localizedFalFallbackMessage(e, localizations),
                reason: e,
              );
              continue;
            } else if (!hasTriedDynamicServerFallback &&
                shouldFallbackServerErrorToDynamic(e, apiModelIdForSend)) {
              await switchToDynamicFallback(reason: e);
              continue;
            } else {
              rethrow;
            }
          }
        }

        // Circuit breaker: if the original model failed and fallback succeeded,
        // remember the failure so we skip the failing model next time.
        if (preFallbackModelId != (apiModelIdForSend ?? 'cortex/auto') &&
            preFallbackModelId != 'cortex/auto') {
          _circuitBreaker.recordFailure(preFallbackModelId);
          debugPrint(
            "SendService: Added '$preFallbackModelId' to circuit breaker.",
          );
        }

        // Only update UI provider if user is still on this conversation.
        if (_isConversationActive(convId)) {
          _syncActiveMessageFromBackgroundBuffer(
            convId,
            aiMessageIndex,
            apiModelIdForSend!,
          );
          _applyStreamCompletionStatus(convId, aiMessageIndex);
          _conversationProvider.finishBotResponse(aiMessageIndex);
        } else {
          // Background: persist the final message to DB.
          await _backgroundWriter.complete(
            convId,
            aiMessageIndex,
            apiModelIdForSend!,
          );
          if (_isConversationActive(convId)) {
            _syncActiveMessageFromBackgroundBuffer(
              convId,
              aiMessageIndex,
              apiModelIdForSend!,
            );
            _applyStreamCompletionStatus(convId, aiMessageIndex);
            _conversationProvider.finishBotResponse(aiMessageIndex);
          }
        }

        // -------------------------------------------------------------------
        // IMAGE TAG INTERCEPT: If the model responded with only "<image>"
        // (or variants like "<image>prompt</image>"), it means the text model
        // tried to delegate to image generation but can't do it itself.
        // We intercept this, hide the tag, and re-route to an actual
        // image-generating model.
        // -------------------------------------------------------------------
        if (_isConversationActive(convId)) {
          final messages = _conversationProvider.messages;
          if (aiMessageIndex >= 0 && aiMessageIndex < messages.length) {
            final botText = messages[aiMessageIndex].text.trim();
            // Match patterns: <image>, <image>some prompt</image>, <image />
            final imageTagRegex = RegExp(
              r'^\s*<image\s*/?\s*>.*$|^\s*<image>(.*?)</image>\s*$',
              caseSensitive: false,
              dotAll: true,
            );
            if (imageTagRegex.hasMatch(botText)) {
              debugPrint(
                "[SendService] <image> tag intercepted. Re-routing to image model...",
              );

              // Extract prompt from tag if present, otherwise use original user text
              final tagMatch = RegExp(
                r'<image>(.*?)</image>',
                caseSensitive: false,
                dotAll: true,
              ).firstMatch(botText);
              final imagePrompt =
                  (tagMatch != null && tagMatch.group(1)!.trim().isNotEmpty)
                  ? tagMatch.group(1)!.trim()
                  : text; // fall back to original user prompt

              // Clear the bot's <image> tag text
              _conversationProvider.updateMessageAtIndex(
                aiMessageIndex,
                messages[aiMessageIndex].copyWith(text: ""),
              );

              // Find the first available image generation model (non-premium first)
              final allModels = _modelService.getCachedModelsSync();
              final imageModels = allModels
                  .where(
                    (m) =>
                        m.category == 'image' &&
                        m.outputs['image'] == true &&
                        m.type == 'online',
                  )
                  .toList();

              if (imageModels.isNotEmpty) {
                // Prefer free models, then premium
                final freeImageModels = imageModels
                    .where((m) => !m.isPremium)
                    .toList();
                final chosenModel = freeImageModels.isNotEmpty
                    ? freeImageModels.first
                    : imageModels.first;

                debugPrint(
                  "[SendService] Re-routing to image model: ${chosenModel.id}",
                );

                if (!context.mounted) return false;

                // Re-send using the image model (recursive call with override)
                await sendMessage(
                  messageText: imagePrompt,
                  context: context,
                  localizations: localizations,
                  overrideModelId: chosenModel.id,
                  isRegenerate: false,
                );
                return true; // Exit early — the re-routed call handles everything
              } else {
                debugPrint(
                  "[SendService] No image generation models available. Showing fallback text.",
                );
                _conversationProvider.updateMessageAtIndex(
                  aiMessageIndex,
                  messages[aiMessageIndex].copyWith(
                    text: localizations.errorNoModelsAvailable,
                  ),
                );
              }
            }
          }
        }

        if (_inputProvider.isVoiceModeActive && _isConversationActive(convId)) {
          _voiceService.onAiResponseFinished();
        }
      }

      // -----------------------------------------------------------------------
      // 6. ANALYTICS & HISTORY
      // -----------------------------------------------------------------------
      if (!isAutoRouter) {
        ChatStorageService.addRecentModel(
          apiModelIdForSend!,
          langCode: langCode,
          modelService: _modelService,
        ).ignore();
      }

      if (!isRegenerate &&
          !isContinue &&
          !isHidden &&
          !flowParticipantTurn &&
          currentAttachmentPaths.isEmpty &&
          context.mounted) {
        if (!isFluxId(targetConvId)) ExamReminderSuggestion.offer(context, text);
      }

      AnalyticsService().logMessageSent(
        modelType: !isServerSide ? 'offline' : 'online',
        hasAttachments: currentAttachmentPaths.isNotEmpty,
      );

      if (!isRegenerate &&
          !isHidden &&
          !flowParticipantTurn &&
          context.mounted) {
        try {
          context
              .read<ExtrovertNotificationService>()
              .recordSentMessageAndMaybeRequestPermission()
              .ignore();
        } catch (e) {
          debugPrint(
            '[SendService] Notification permission prompt scheduling skipped',
          );
        }
      }

      // Mark background task complete and send notification if needed.
      if (targetConvId != null &&
          targetIsServerSide &&
          (!_isConversationActive(targetConvId) || _isAppInBackground()) &&
          _backgroundTaskService.isActive(targetConvId)) {
        final chatTitle = await _getChatTitleForNotification(targetConvId);
        _backgroundTaskService.markComplete(targetConvId);
        if (!isFluxId(targetConvId)) {
          _sendBackgroundCompletionNotification(
            notificationOwner,
            targetConvId,
            chatTitle,
            localizations,
          );
        }
      }

      return true;
    } catch (e) {
      if (e is UserCancelledException) return false;

      // CRITICAL: Only show error in UI if the user is still on this chat.
      // Otherwise the error message would corrupt a completely different chat!
      if (targetConvId == null || _isConversationActive(targetConvId)) {
        _handleSendError(
          e,
          isRegenerate,
          targetAiMessageIndex ?? regenerateAiIndex,
          localizations,
          failedUserText: displayText,
          failedAttachmentPaths: currentAttachmentPaths,
          failedMode: activeMode.name,
          failedPlugins: retryPlugins,
          failedModel: overrideModelId ?? (sessionProvider.isDynamicChat
              ? 'cortex/auto' : sessionProvider.modelId),
          generationTarget: generationTarget,
          langCode: langCode,
        );
      } else {
        if (targetAiMessageIndex != null) {
          await _backgroundWriter.fail(
            targetConvId,
            targetAiMessageIndex,
            targetModelIdForSend,
            e,
            localizations,
          );
        }
        debugPrint(
          '[SendService] Background error for $targetConvId (suppressed)',
        );
      }
      return false;
    } finally {
      _retryTimer?.cancel();
      if (targetConvId != null) {
        _activeSendConversations.remove(targetConvId);
        _backgroundTaskService.markComplete(targetConvId);
      }
    }
  }

  Future<void> _delayed(Duration duration) {
    _retryTimer?.cancel();
    final completer = Completer<void>();
    _retryTimer = Timer(duration, () => completer.complete());
    return completer.future;
  }

  bool _isAppInBackground() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
  }

  void _syncActiveMessageFromBackgroundBuffer(
    String convId,
    int aiMessageIndex,
    String modelId,
  ) {
    if (!_isConversationActive(convId)) return;

    _conversationProvider.flushStreamUpdates();
    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

    final currentMessage = messages[aiMessageIndex];
    if (currentMessage.isUserMessage) return;

    final bufferedText = _backgroundTaskService.peekBuffer(convId);
    final backgroundAttachments = _backgroundTaskService.getMediaAttachments(
      convId,
    );
    final mergedAttachments = List<String>.from(currentMessage.attachmentPaths);
    for (final path in backgroundAttachments) {
      if (!mergedAttachments.contains(path)) {
        mergedAttachments.add(path);
      }
    }

    var updatedMessage = currentMessage;
    if (bufferedText.isNotEmpty &&
        bufferedText != currentMessage.text &&
        bufferedText.length >= currentMessage.text.length) {
      updatedMessage = updatedMessage.copyWith(text: bufferedText);
    }
    if (mergedAttachments.length != currentMessage.attachmentPaths.length) {
      updatedMessage = updatedMessage.copyWith(
        attachmentPaths: mergedAttachments,
      );
    }
    if (updatedMessage.model == null) {
      updatedMessage = updatedMessage.copyWith(model: modelId);
    }

    if (updatedMessage != currentMessage) {
      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        updatedMessage,
      );
      _conversationProvider.flushStreamUpdates();
    }
  }

  /// Applies the server's explicit completion verdict (terminal `done` SSE
  /// event, `truncated: true`) to the in-memory AI message. Called right
  /// before `finishBotResponse` so the marker is part of the finalized
  /// message and gets persisted with it.
  void _applyStreamCompletionStatus(String convId, int aiMessageIndex) {
    if (!_backgroundTaskService.isTruncated(convId)) return;
    if (!_isConversationActive(convId)) return;
    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;
    final message = messages[aiMessageIndex];
    if (message.isUserMessage || message.isError || message.isIncomplete) {
      return;
    }
    _conversationProvider.updateMessageAtIndex(
      aiMessageIndex,
      message.copyWith(isIncomplete: true),
    );
  }

  /// Checks the daily guest limit and returns true if the user can send a message.
  /// If the user is blocked, it shows the bottom sheet and returns false.
  Future<bool> checkGuestLimit(
    BuildContext context,
    AppLocalizations localizations,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final String today = DateTime.now().toIso8601String().substring(0, 10);

    final String lastDate = prefs.getString('guest_message_date') ?? '';
    int guestMessageCount = prefs.getInt('guest_message_count') ?? 0;

    if (lastDate != today) {
      guestMessageCount = 0;
      await prefs.setString('guest_message_date', today);
    }

    guestMessageCount++;
    await prefs.setInt('guest_message_count', guestMessageCount);

    // Guest limit check is now performed before this method is called.
    if ([5, 10, 25, 50, 100].contains(guestMessageCount)) {
      if (context.mounted) {
        showGuestLimitSheet(context, localizations);
      }
      return false; // Blocked this time
    }

    return true; // Allowed
  }

  /// Gets the conversation title for the notification.
  Future<String> _getChatTitleForNotification(String convId) =>
      BackgroundNotifier.getChatTitle(convId);

  /// Sends a local push notification when a background chat finishes.
  void _sendBackgroundCompletionNotification(
    String? owner,
    String convId,
    String chatTitle,
    AppLocalizations localizations,
  ) => BackgroundNotifier.sendCompletionNotification(
    owner: owner,
    convId: convId,
    chatTitle: chatTitle,
    localizations: localizations,
  );
}

