part of '../screen.dart';

extension _MainScreenStateNavigation on MainScreenState {
  Widget _getAxonWidget(
    bool isOpen,
    int activeTab,
    double standardAxonWidth, {
    bool pinned = false,
  }) {
    if (_cachedAxonWidget != null &&
        _cachedPinned == pinned &&
        _cachedAxonIsOpen == isOpen &&
        _cachedAxonActiveTab == activeTab &&
        _cachedAxonWidth == standardAxonWidth) {
      return _cachedAxonWidget!;
    }
    _cachedPinned = pinned;
    _cachedAxonWidth = standardAxonWidth;
    _cachedAxonIsOpen = isOpen;
    _cachedAxonActiveTab = activeTab;
    return _cachedAxonWidget = Axon(
      key: _drawerKey,
      onNewChatTap: () => startNewConversation(),
      onLibraryTap: switchToLibrary,
      onTasksTap: openTasksScreen,
      onDocumentsTap: _openDocumentLibrary,
      onCreateAITap: switchToCreate,
      onArtsTap: openArtsScreen,
      onRoleplayTap: openRoleplayScreen,
      onNewsTap: openNewsScreen,
      onCloseAxon: closeAxon,
      onOpenAxon: () => _animateAxonTo(1.0),
      entranceAnimation: pinned ? kAlwaysCompleteAnimation : _axonController,
      referenceWidth: standardAxonWidth,
      activeTab: activeTab,
      isOpen: isOpen,
    );
  }

  List<Color> _getGradientColors(Color dividerColor) {
    if (_cachedDividerColor == dividerColor && _cachedGradientColors != null) {
      return _cachedGradientColors!;
    }
    _cachedDividerColor = dividerColor;
    return _cachedGradientColors = [
      dividerColor.withValues(alpha: 0.0),
      dividerColor.withValues(alpha: 0.3),
      dividerColor.withValues(alpha: 0.3),
      dividerColor.withValues(alpha: 0.0),
    ];
  }

  Future<void> _handleWidgetContinue(String prompt, String answer) async {
    if (!mounted || prompt.trim().isEmpty || answer.trim().isEmpty) return;
    await context.read<AppInitializer>().onCoreServicesReady;
    if (!mounted) return;

    _updateCurrentView(MainScreenView.chat);
    closeAxon();
    final session = context.read<ChatSessionProvider>();
    final conversation = context.read<ConversationProvider>();
    context.read<InputProvider>().resetInputState();
    await conversation.importWidgetQaSession(
      id: const Uuid().v4(),
      prompt: prompt,
      answer: answer,
      modelId: session.modelId ?? 'cortex/auto',
      modelTitle: session.modelTitle,
      modelImagePath: session.modelImagePath,
    );
  }

  void _tryLaunchFocus() {
    if (_launchConsumed || !_sessionReady || !_greetingReady) return;
    _launchConsumed = true;
    final chat = context.read<ConversationProvider>();
    if (!Pref.keyboard.enabled ||
        _axonInteraction != 0 ||
        chat.conversationID != null ||
        chat.messages.isNotEmpty ||
        chat.isLoadingMessages ||
        context.read<InputProvider>().isVoiceModeActive) {
      return;
    }
    _requestChatKeyboardFocus(initial: true);
  }

  // Wait for the actual drawer dismissal, then for the composer to be
  // attached and ExcludeFocus to be lifted. Never poll or reopen a closed IME.
  void _requestChatKeyboardFocus({bool initial = false}) {
    final generation = ++_keyboardOpenGeneration;
    void dispatch() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            generation != _keyboardOpenGeneration ||
            _currentView != MainScreenView.chat ||
            _axonIsPresent ||
            _isDialogOpen ||
            _isSearchFocused ||
            ModalRoute.isCurrentOf(context) != true ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed ||
            context.read<InputProvider>().isVoiceModeActive) {
          return;
        }
        final chat = context.read<ConversationProvider>();
        if (initial &&
            (chat.conversationID != null ||
                chat.messages.isNotEmpty ||
                chat.isLoadingMessages ||
                !Pref.keyboard.enabled)) {
          return;
        }
        chatScreenKey.currentState?.requestKeyboardFocus();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    if (!_axonController.isAnimating) {
      dispatch();
      return;
    }
    void settled(AnimationStatus status) {
      if (_axonController.isAnimating) return;
      _axonController.removeStatusListener(settled);
      if (_axonController.value == 0) dispatch();
    }

    _axonController.addStatusListener(settled);
  }

  void _navigationToggleAxon() {
    if (SidebarPane.fits(MediaQuery.sizeOf(context))) return;
    if (_axonController.value < 0.5) {
      AnalyticsService().logSidebarOpened();
      _animateAxonTo(1.0);
    } else {
      _closeAxonWithAnimation();
    }
  }

  // --- VIEW SWITCHING ---

  void _updateCurrentView(MainScreenView view) {
    if (_currentView == view) return;
    if (view != MainScreenView.chat) {
      _launchConsumed = true;
      ++_keyboardOpenGeneration;
    }
    _updateView(() => _currentView = view);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TabProvider>().setSelectedIndex(_getCurrentViewIndex());
      }
    });
  }

  void _navigationSwitchToLibrary({bool pulse = false}) {
    _forceCloseKeyboard();
    if (_currentView == MainScreenView.library && pulse) {
      libraryScreenKey.currentState?.triggerPulseAnimation();
      closeAxon();
      return;
    }

    _updateCurrentView(MainScreenView.library);
    AnalyticsService().logLibraryScreen();
    AnalyticsService().logTabSwitched('library');
    closeAxon();

    if (pulse) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          libraryScreenKey.currentState?.triggerPulseAnimation();
        }
      });
    }
  }

  void _navigationOpenNewsScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.news);
    AnalyticsService().logNewsScreen();
    AnalyticsService().logTabSwitched('news');
    closeAxon();
  }

  void _navigationSwitchToCreate() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.create);
    AnalyticsService().logTabSwitched('create');
    closeAxon();
  }

  void _navigationOpenRoleplayScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.roleplay);
    closeAxon();
  }
}
