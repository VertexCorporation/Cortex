part of '../screen.dart';

extension _MainScreenStateConversations on MainScreenState {
  Future<void> _conversationsOpenConversation(ConversationManager manager) async {
    final interaction = _axonInteraction;
    _forceCloseKeyboard();

    // CRITICAL FIX: Set loading state synchronously NO MATTER WHAT!
    // If we await CoreServices *before* setting this, the UI stays 'false' and renders the EmptyScreen
    // while the heavy initialization is happening in the background!
    context.read<ConversationProvider>().setLoadingMessages(true);
    _updateCurrentView(MainScreenView.chat);

    await context.read<AppInitializer>().onCoreServicesReady;

    if (!mounted || interaction != _axonInteraction) return;

    AnalyticsService().logChatScreen();
    AnalyticsService().logTabSwitched('chat');

    // CRITICAL: Clear editing mode when switching to a different conversation
    // This preserves the global draft but clears editing-specific state
    context.read<InputProvider>().resetInputState();

    final ReadService readService = context.read<ReadService>();
    final LocaleProvider localeProvider = context.read<LocaleProvider>();
    await readService.loadConversation(
      manager,
      languageCode: localeProvider.locale.languageCode,
    );

    if (mounted) {
      final session = context.read<ChatSessionProvider>();
      if (session.selectedModel?.isServerSide == false) {
        context.read<InputProvider>().setFeatureMode(ChatInputMode.offline);
      } else {
        context.read<InputProvider>().setFeatureMode(ChatInputMode.none);
      }
    }

    AnalyticsService().logConversationStarted(isNew: false);
    if (!mounted || interaction != _axonInteraction) return;
    closeAxon();
  }

  void _conversationsStartNewConversation({
    File? attachment,
    bool imageAttachment = false,
    String? removalPrompt,
    bool closeSidebar = true,
    bool autoFocus = false,
    bool restoreDefaultModel = true,
    bool preserveVoiceMode = false,
  }) {
    final interaction = _axonInteraction;
    final owner = removalPrompt == null ? null : FirebaseAuth.instance.currentUser?.uid;
    _launchConsumed = true;
    if (!autoFocus) {
      _forceCloseKeyboard();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || interaction != _axonInteraction) return;
      _updateCurrentView(MainScreenView.chat);
      AnalyticsService().logChatScreen();
      AnalyticsService().logTabSwitched('chat');

      final session = context.read<ChatSessionProvider>();
      final conv = context.read<ConversationProvider>();
      final input = context.read<InputProvider>();
      final voiceService = context.read<VoiceService>();

      // Voice entry keeps its immediate composer state during chat reset.
      // Ordinary new-chat actions still tear down the voice session.
      if (input.isVoiceModeActive && !preserveVoiceMode) {
        await voiceService.stopSession();
        input.setVoiceModeActive(false);
      }

      // BACKGROUND CHAT SUPPORT: Instead of stopping the active response,
      // let it continue generating in the background. The SendService will
      // detect that the ConversationProvider no longer points to the old chat
      // and will buffer chunks via BackgroundTaskService.
      // The explicit Stop button in the chat UI still works for the active chat.

      if (!mounted || interaction != _axonInteraction) return;
      context.read<ReadService>().cancelPendingLoad();
      if (removalPrompt != null && FirebaseAuth.instance.currentUser?.uid != owner) return;
      conv.clearConversation();
      input.resetInputState();
      if (attachment != null) {
        input.addAttachment(attachment, isImage: imageAttachment);
      }
      AnalyticsService().logConversationStarted(isNew: true);

      if (closeSidebar) {
        closeAxon();
      }

      if (restoreDefaultModel) {
        final previous = session.selectedModel;
        await session.restoreNewChatModel(() => mounted &&
            conv.conversationID == null && !conv.isLoadingMessages &&
            identical(previous, session.selectedModel));
        if (!mounted || conv.conversationID != null || conv.isLoadingMessages) return;
      }
      if (removalPrompt != null && imageAttachment && attachment != null) {
        final strings = AppLocalizations.of(context)!;
        final sender = context.read<SendService>();
        final guest = context.read<UserProvider>().isAnonymous;
        if (guest && !await sender.checkGuestLimit(context, strings)) return;
        if (!mounted || FirebaseAuth.instance.currentUser?.uid != owner ||
            _currentView != MainScreenView.chat || conv.conversationID != null ||
            conv.isWaitingForResponse || input.attachments.length != 1 ||
            input.attachments.single.file.path != attachment.path) {
          return;
        }
        // SendService snapshots the image and mode before its first await.
        // Never include the user's existing text draft in this operation.
        input.setFeatureMode(ChatInputMode.imageGeneration);
        final request = sender.sendMessage(
          context: context,
          localizations: strings,
          messageText: removalPrompt,
          overrideModelId: 'cortex/auto',
        );
        input.setFeatureMode(ChatInputMode.none);
        await request;
        return;
      }

      // AUTO-FOCUS: Request focus ONLY if we are navigating to the chat screen
      // (closeSidebar is true) OR if the sidebar is already fully closed.
      // If the user deleted a chat inside Axon (closeSidebar: false), suppress keyboard popup!
      if (closeSidebar || _axonController.value == 0.0) {
        if (mounted) {
          _requestChatKeyboardFocus();
        }
      }
    });
    // This callback can be registered while the app is between frames.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _conversationsStartChatWithModel(ModelEntity model) {
    _forceCloseKeyboard();
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        _updateCurrentView(MainScreenView.chat);
        await context.read<SelectionService>().selectModel(model);

        closeAxon();

        // AUTO-FOCUS: Request keyboard focus after model selection is complete
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _requestChatKeyboardFocus();
          }
        });
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });
    return completer.future;
  }

  void _forceCloseKeyboard() {
    ++_keyboardOpenGeneration;
    if (!_isDialogOpen && !_isSearchFocused) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }
}
