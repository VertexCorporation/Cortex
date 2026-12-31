import 'package:cortex/analytics/journey.dart';
import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/flux.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/plugins/client.dart';
import 'package:cortex/plugins/implicit.dart';
import 'package:cortex/plugins/model.dart' show Plugin, PluginCatalog;
import 'package:cortex/plugins/turn.dart';
import 'package:cortex/skills/scope.dart';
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
import 'send/variant.dart';

export 'send/policies.dart';

part 'send/generated_media.dart';
part 'send/memory.dart';
part 'send/recovery.dart';
part 'send/server_turn.dart';

part 'send/dispatch.dart';
part 'send/attempts.dart';
part 'send/preparation.dart';
part 'send/tool_loop.dart';
part 'send/completion.dart';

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
    // Capture on send. Switching chat or touching the next draft must
    // never change this request or a later tool round.
    final webSearchRequested = _inputProvider.enableWebSearch;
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
    List<String> currentAttachmentPaths = [];

    final startingConversation = _conversationProvider.conversationID;
    final activeMode = retryUserMessage == null
        ? _inputProvider.featureMode
        : ChatInputMode.values.firstWhere(
            (mode) => mode.name == retryUserMessage.inputMode,
            orElse: () => ChatInputMode.none,
          );
    // Captured with the rest of the turn; see [skillsFit] for the exclusions.
    final skill =
        flowMode ||
            flowParticipantTurn ||
            _voiceService.isFlowActive ||
            !skillsFitMode(activeMode)
        ? null
        : _inputProvider.skillFor(startingConversation)?.prompt;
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

    return _dispatchMessage(
      context: context,
      localizations: localizations,
      selectedPlugins: selectedPlugins,
      isRegenerate: isRegenerate,
      retryUserMessage: retryUserMessage,
      regenerateAiIndex: regenerateAiIndex,
      overrideModelId: overrideModelId,
      isHidden: isHidden,
      flowMode: flowMode,
      flowParticipant: flowParticipant,
      flowParticipantTurn: flowParticipantTurn,
      isContinue: isContinue,
      sessionProvider: sessionProvider,
      flux: flux,
      notificationOwner: notificationOwner,
      retryPlugins: retryPlugins,
      pluginOwner: pluginOwner,
      webSearchRequested: webSearchRequested,
      cancelEpoch: cancelEpoch,
      text: text,
      currentAttachmentPaths: currentAttachmentPaths,
      startingConversation: startingConversation,
      activeMode: activeMode,
      skill: skill,
    );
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

  /// Checks the daily guest limit and returns true if the user can send a message.
  /// If the user is blocked, it shows the bottom sheet and returns false.
  Future<bool> checkGuestLimit(
    BuildContext context,
    AppLocalizations localizations,
  ) => _completionCheckGuestLimit(context, localizations);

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
