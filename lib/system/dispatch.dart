part of '../screen.dart';

extension _SystemDispatch on MainScreenState {
  bool _ownsReply(ReplyAction action) =>
      mounted && FirebaseAuth.instance.currentUser?.uid == action.owner;

  Future<void> _handleChatAction(ChatAction action) async {
    if (!mounted || (action is ReplyAction && !_ownsReply(action))) return;
    final input = context.read<InputProvider>();
    final conversation = context.read<ConversationProvider>();
    final session = context.read<ChatSessionProvider>();
    final strings = AppLocalizations.of(context)!;
    if (action is ComposeAction && action.importFailed) {
      IntrovertNotificationService.show(context, strings.requestFailed,
          type: NotificationType.error);
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && route.isActive && !route.isCurrent) {
      Navigator.of(context).popUntil((r) => r == route || r.isFirst);
    }
    _updateCurrentView(MainScreenView.chat);
    closeAxon();
    final focusOnly =
        action is ComposeAction && action.image == null && action.text.isEmpty;
    final hasDraft =
        input.hasAttachments ||
        input.globalDraft.isNotEmpty ||
        input.isEditingMode ||
        input.isAttachmentLoading ||
        input.isVoiceRecording;
    if (hasDraft && focusOnly) {
      _requestChatKeyboardFocus();
      return;
    }
    if (hasDraft) {
      final replace = await showCortexDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(shape:CortexGlass.shape,backgroundColor:CortexGlass.dialog,
          title: Text(strings.replaceSystemDraft),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(strings.confirm),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    if (input.isVoiceModeActive) {
      await context.read<VoiceService>().stopSession();
      if (!mounted) return;
      input.setVoiceModeActive(false);
    }
    if (action is ReplyAction) {
      await _reply(action, strings);
      return;
    }
    final draft = action as ComposeAction;
    final image = draft.image == null ? null : File(draft.image!);
    if (image != null && !await image.exists()) {
      if (mounted) _actionFailed(strings);
      return;
    }
    if (!mounted) return;
    conversation.clearConversation();
    input.resetInputState();
    // Never add untrusted text to a previous chat or its selected tools.
    // Keep the user's default for text. Images need the vision-capable router.
    if (image != null) {
      session.startDynamicConversation(savePreference: false);
      input.addAttachment(image, isImage: true);
    } else {
      await session.initializeDefaultSession();
      if (!mounted) return;
    }
    input.setGlobalDraftFromAction(draft.text);
    _requestChatKeyboardFocus();
  }

  Future<void> _reply(ReplyAction reply, AppLocalizations strings) async {
    if (!mounted || !_ownsReply(reply)) return;
    final input = context.read<InputProvider>();
    final chat = context.read<ConversationProvider>();
    final session = context.read<ChatSessionProvider>();
    final sender = context.read<SendService>();
    final user = context.read<UserProvider>();
    final language = context.read<LocaleProvider>().locale.languageCode;
    final manager = await ConversationManager.fromId(
      reply.conversationId,
      langCode: language,
      modelService: context.read<ModelService>(),
    );
    if (!mounted || !_ownsReply(reply)) return;
    if (manager == null) {
      _actionFailed(strings);
      return;
    }
    input.clearAllInput();
    await context.read<ReadService>().loadConversation(
      manager,
      languageCode: language,
    );
    bool targetReady() =>
        _ownsReply(reply) &&
        _currentView == MainScreenView.chat &&
        chat.conversationID == reply.conversationId &&
        !chat.isLoadingMessages &&
        chat.messages.isNotEmpty &&
        !input.hasAttachments &&
        !input.isEditingMode &&
        !input.isVoiceModeActive &&
        input.globalDraft.isEmpty;
    if (!mounted || !targetReady()) {
      if (mounted) _actionFailed(strings);
      return;
    }
    if (chat.isWaitingForResponse ||
        (session.chatLimitManager?.isLimitExceeded(chat.messages) ?? false) ||
        (user.isAnonymous && !await sender.checkGuestLimit(context, strings))) {
      if (targetReady()) input.setGlobalDraftFromAction(reply.text);
      return;
    }
    if (!mounted || !targetReady()) return;
    final sent = await sender.sendMessage(
      context: context,
      localizations: strings,
      messageText: reply.text,
    );
    if (!sent && targetReady()) {
      input.setGlobalDraftFromAction(reply.text);
    }
  }

  void _actionFailed(AppLocalizations strings) {
    IntrovertNotificationService.show(context,strings.requestFailed,type:NotificationType.error);
  }
}
