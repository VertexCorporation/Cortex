import 'package:cortex/sheet.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/space/view.dart';
import 'package:cortex/plugins/client.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/screen.dart

import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:uuid/uuid.dart';

import 'package:cortex/analytics/service.dart';
import 'package:cortex/theme.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'main.dart';

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'dart:io' show File;

import 'axon/transition.dart';
import 'axon/view.dart';
import 'chat/controller.dart';
import 'chat/providers/conversation.dart';
import 'chat/providers/input.dart';
import 'chat/providers/session.dart';
import 'chat/services/read.dart';
import 'chat/services/select.dart';
import 'chat/services/voice.dart';
import 'axon/inbox/logic/manager.dart';
import 'axon/inbox/panel/view.dart'; // [NEW] For global panel close
import 'initialization.dart';
import 'language.dart';
import 'library/backend/data/entity.dart';
import 'library/backend/data/service.dart';
import 'library/providers/catalog.dart';
import 'library/providers/local.dart';
import 'library/screen/models/controller.dart';
import 'library/screen/new/controller.dart';
import 'news/view.dart';
import 'arts/screen.dart';
import 'roleplay/screens/discover.dart';
import 'notifications/introvert.dart';

import 'rag/screens/documents.dart';
import 'tasks/screen.dart';
import 'stack.dart';
import 'boundary.dart';
import 'chat/services/send.dart';
import 'l10n/app_localizations.dart';
import 'server/user.dart';
import 'system/actions.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

part 'system/dispatch.dart';

enum MainScreenView {
  chat,
  library,
  news,
  create,
  arts,
  roleplay,
  documents,
  tasks,
  plugins,
  space;

  bool get noticesFromTop => this == MainScreenView.chat;

  GlobalKey? get noticeAnchor => switch (this) {
    MainScreenView.space => IntrovertNotificationService.spaceSearch,
    MainScreenView.plugins => IntrovertNotificationService.pluginsSearch,
    _ => null,
  };
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  MainScreenState createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const MethodChannel _widgetChannel = MethodChannel(
    'com.vertex.cortex/widget',
  );
  final GlobalKey<ChatControllerState> chatScreenKey =
      GlobalKey<ChatControllerState>();
  final GlobalKey<LibraryScreenState> libraryScreenKey =
      GlobalKey<LibraryScreenState>();

  bool get chatVisible => _currentView == MainScreenView.chat;
  bool get noticesFromTop => _currentView.noticesFromTop;
  GlobalKey? get noticeAnchor => _currentView.noticeAnchor;
  MainScreenView _currentView = MainScreenView.chat;

  Animation<double> get axonAnimation => _axonController;
  late AnimationController _axonController;
  late AnimationController _searchModeController;
  AnimationController? _elasticController;

  double _elasticWidth = 0.0;
  bool _ignoreDrag = false;
  bool _isSearchFocused = false;
  bool _isDialogOpen = false;
  bool _sessionReady = false;
  bool _greetingReady = false;
  bool _launchConsumed = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _launchConsumed = true;
      ++_keyboardOpenGeneration;
    }
  }

  int _keyboardOpenGeneration = 0;
  int _axonInteraction = 0;

  // animateTo(0) can finish with status.completed. Check the actual
  // offset, including the first tick of an opening animation.
  bool get _axonIsPresent =>
      _axonController.value > 0 || _axonController.isAnimating;

  void _beginAxonInteraction() {
    ++_axonInteraction;
    ++_keyboardOpenGeneration;
    _launchConsumed = true;
    // Do not schedule blind hide retries: search or rename may own focus
    // by the time they fire. ExcludeFocus keeps the composer out instead.
    _forceCloseKeyboard();
  }

  double _accumulatedDrag = 0.0;
  bool _hasTriggeredNavigation = false;

  // PERF: Cache gradient colors so build() doesn't allocate a new List<Color>
  // on every frame. Recomputed only when the theme's divider color changes.
  List<Color>? _cachedGradientColors;
  Color? _cachedDividerColor;

  // PERF: Cache Axon widget to avoid rebuilding the entire sidebar on every frame
  // during animation, preventing massive UI lag on the conversation list.
  final _tabsKey = GlobalKey();
  final _drawerKey = GlobalKey();
  bool _cachedPinned = false;
  Widget? _cachedAxonWidget;
  bool _cachedAxonIsOpen = false;
  int _cachedAxonActiveTab = -1;
  double? _cachedAxonWidth;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (defaultTargetPlatform == TargetPlatform.android) {
      _widgetChannel.setMethodCallHandler((call) async {
        if (call.method == 'onWidgetContinue' && call.arguments is Map) {
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          await _handleWidgetContinue(
            args['prompt']?.toString() ?? '',
            args['answer']?.toString() ?? '',
          );
        }
      });
      _widgetChannel
          .invokeMethod<dynamic>('consumeInitialWidgetQa')
          .then((data) {
            if (data is Map) {
              _handleWidgetContinue(
                data['prompt']?.toString() ?? '',
                data['answer']?.toString() ?? '',
              );
            }
          })
          .catchError((_) {});
    }
    _axonController = AnimationController(
      vsync: this,
      duration: axonOpenDuration,
      value: 0.0,
    );

    _searchModeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 0.0,
    );

    // Log initial chat screen view
    AnalyticsService().logChatScreen();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ModelCatalogProvider>().initialize(context: context);
      context.read<ModelLocalStateProvider>().initialize(context: context);
      context.read<AppInitializer>().onCoreServicesReady.then((_) {
        if (mounted) warmPluginCatalog(Localizations.localeOf(context).languageCode);
      });
    });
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

  @override
  void dispose() {
    ChatActions.instance.detach(_handleChatAction);
    WidgetsBinding.instance.removeObserver(this);
    _axonController.dispose();
    _searchModeController.dispose();
    _elasticController?.dispose();
    super.dispose();
  }

  void setDialogOpen(bool isOpen) {
    _isDialogOpen = isOpen;
  }

  void sessionReady() {
    if (!mounted) return;
    ChatActions.instance.attach(_handleChatAction);
    _sessionReady = true;
    _tryLaunchFocus();
  }

  void greetingReady() {
    _greetingReady = true;
    _tryLaunchFocus();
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

  // --- DRAWER & GESTURE LOGIC ---

  void toggleAxon() {
    if (SidebarPane.fits(MediaQuery.sizeOf(context))) return;
    if (_axonController.value < 0.5) {
      AnalyticsService().logSidebarOpened();
      _animateAxonTo(1.0);
    } else {
      _closeAxonWithAnimation();
    }
  }

  void closeAxon() {
    if (_axonController.value > 0.0) {
      _closeAxonWithAnimation();
    }
  }

  void _openDocumentLibrary() {
    closeAxon();
    _updateCurrentView(MainScreenView.documents);
  }

  String? _pluginUid;
  void openPlugins(String uid) {
    warmPluginCatalog(Localizations.localeOf(context).languageCode);
    _pluginUid = uid;
    closeAxon();
    _updateCurrentView(MainScreenView.plugins);
  }

  void openSpace() {
    closeAxon();
    _updateCurrentView(MainScreenView.space);
  }

  void openTasksScreen() {
    closeAxon();
    _updateCurrentView(MainScreenView.tasks);
  }

  void _closeAxonWithAnimation() {
    // Close any open context menu (Long Press Panel)
    ActionPanelController.closeCurrent();

    AnalyticsService().logSidebarClosed();

    if (_isSearchFocused) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _isSearchFocused = false);
      _searchModeController.reverse();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }

    if (_elasticWidth > 0) {
      setState(() => _elasticWidth = 0.0);
    }
    _animateAxonTo(0.0);
  }

  void _animateAxonTo(double target) {
    if (target > 0.0) {
      _beginAxonInteraction();
    }
    final mobile = MediaQuery.sizeOf(context).width < CortexDesign.expanded;
    _axonController.animateTo(
      target,
      duration: axonSettleDuration(
        from: _axonController.value,
        target: target,
        reduced: MediaQuery.disableAnimationsOf(context),
      ),
      curve: mobile ? Curves.easeOut : Curves.easeOutCubic,
    );
  }

  // --- DRAWER & GESTURE LOGIC (RTL ADAPTED) ---
  bool _startedOpen = false;

  void _onDragStart(DragStartDetails details) {
    _startedOpen = _axonController.value >= 0.5;
    _accumulatedDrag = 0.0;
    _hasTriggeredNavigation = false;

    final double screenW = MediaQuery.of(context).size.width;
    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;

    if (isRtl) {
      if (details.globalPosition.dx < 25.0) {
        _ignoreDrag = true;
        return;
      }
    } else {
      if ((screenW >= CortexDesign.expanded || !_startedOpen) &&
          details.globalPosition.dx > screenW - 25.0) {
        _ignoreDrag = true;
        return;
      }
    }

    _ignoreDrag = false;

    // Auto-close any open panel when user starts dragging the drawer
    ActionPanelController.closeCurrent();

    if (_axonController.value == 0) {
      _beginAxonInteraction();
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_ignoreDrag) return;

    if (!_isSearchFocused) {
      final focusNode = FocusManager.instance.primaryFocus;
      if (focusNode != null && focusNode.hasFocus) {
        focusNode.unfocus();
        SystemChannels.textInput.invokeMethod('TextInput.hide');
      }
    }

    final double screenW = MediaQuery.of(context).size.width;
    // Keep drag distance consistent with the responsive drawer geometry.
    final double standardAxonW = screenW < CortexDesign.expanded
        ? screenW
        : CortexDesign.drawerWidth(screenW);
    // searchGapW is 0 in full-width mode; guard against division by zero.
    final double searchGapW = (screenW * 0.15).clamp(1.0, double.infinity);
    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;

    final double rawDelta = details.primaryDelta!;
    final double delta = isRtl ? -rawDelta : rawDelta;

    if (_currentView == MainScreenView.library &&
        _axonController.value == 0 &&
        !_hasTriggeredNavigation) {
      if (delta < 0) {
        _accumulatedDrag += delta;
        if (_accumulatedDrag.abs() > 60) {
          _hasTriggeredNavigation = true;
          CortexHaptics.lightImpact();
          context.read<ModelCatalogProvider>().openCreateScreen(context);
          _accumulatedDrag = 0.0;
          return;
        }
      }
    }
    // -------------------------------------------------------------

    if (_isSearchFocused) {
      if (delta > 0) {
        if (_axonController.value < 1.0) {
          _axonController.value += delta / standardAxonW;
        } else {
          _searchModeController.value += delta / searchGapW;
        }
      } else {
        if (_searchModeController.value > 0.0) {
          _searchModeController.value += delta / searchGapW;
        } else {
          _axonController.value += delta / standardAxonW;
        }
      }
      return;
    }

    if (screenW < CortexDesign.expanded) {
      _axonController.value += delta / screenW;
      return;
    }
    if (_axonController.value >= 1.0 && delta > 0) {
      setState(() {
        double resistance =
            1.0 - (_elasticWidth / (screenW * 0.3)).clamp(0.0, 0.4);
        _elasticWidth += delta * 0.7 * resistance;
      });
    } else if (_elasticWidth > 0) {
      setState(() {
        _elasticWidth += delta;
        if (_elasticWidth < 0) {
          double remainingDelta = _elasticWidth;
          _elasticWidth = 0.0;
          _axonController.value += remainingDelta / standardAxonW;
        }
      });
    } else {
      _axonController.value += delta / standardAxonW;
    }
  }

  void _onDragEnd(DragEndDetails details) {
    if (_hasTriggeredNavigation) {
      _hasTriggeredNavigation = false;
      return;
    }

    if (_ignoreDrag) {
      _ignoreDrag = false;
      return;
    }

    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;
    final double rawVelocity = details.primaryVelocity ?? 0;
    final double velocity = isRtl ? -rawVelocity : rawVelocity;

    if (MediaQuery.sizeOf(context).width < CortexDesign.expanded) {
      final open = velocity.abs() > 300
          ? velocity > 0
          : _axonController.value > (_startedOpen ? 0.72 : 0.28);
      if (open != _startedOpen) CortexHaptics.selectionClick();
      if (open) {
        _animateAxonTo(1.0);
      } else if (_startedOpen) {
        _closeAxonWithAnimation();
      } else {
        _animateAxonTo(0.0);
      }
      return;
    }

    if (_isSearchFocused) {
      if (velocity < -1200) {
        closeAxon();
        return;
      }
      if (velocity < -500) {
        if (_searchModeController.value > 0.0) {
          _searchModeController.reverse();
        } else {
          closeAxon();
        }
        return;
      }
      if (velocity > 500) {
        _searchModeController.forward();
        _animateAxonTo(1.0);
        return;
      }

      if (_searchModeController.value > 0.5) {
        _searchModeController.forward();
        _animateAxonTo(1.0);
      } else if (_axonController.value > 0.5) {
        _searchModeController.reverse();
        _animateAxonTo(1.0);
      } else {
        closeAxon();
      }
      return;
    }

    if (_elasticWidth > 0) {
      _runElasticSpringBack();
      _axonController.value = 1.0;
      return;
    }

    if (velocity > 300) {
      _animateAxonTo(1.0);
    } else if (velocity < -300) {
      _animateAxonTo(0.0);
    } else {
      // Sensitivity threshold for position: if opened even ~20%, snap it open fully!
      if (_axonController.value > 0.2) {
        _animateAxonTo(1.0);
      } else {
        _animateAxonTo(0.0);
      }
    }
  }

  void _runElasticSpringBack() {
    _elasticController?.dispose();
    _elasticController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    final double startElastic = _elasticWidth;
    final Animation<double> curve = CurvedAnimation(
      parent: _elasticController!,
      curve: Curves.easeOutQuad,
    );

    _elasticController!.addListener(() {
      setState(() {
        _elasticWidth = startElastic * (1 - curve.value);
      });
    });

    _elasticController!.forward();
  }

  // --- VIEW SWITCHING ---

  void _updateCurrentView(MainScreenView view) {
    if (_currentView == view) return;
    if (view != MainScreenView.chat) {
      _launchConsumed = true;
      ++_keyboardOpenGeneration;
    }
    setState(() => _currentView = view);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TabProvider>().setSelectedIndex(_getCurrentViewIndex());
      }
    });
  }

  void switchToLibrary({bool pulse = false}) {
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

  void openNewsScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.news);
    AnalyticsService().logNewsScreen();
    AnalyticsService().logTabSwitched('news');
    closeAxon();
  }

  void switchToCreate() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.create);
    AnalyticsService().logTabSwitched('create');
    closeAxon();
  }

  void openRoleplayScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.roleplay);
    closeAxon();
  }

  void openArtsScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.arts);
    AnalyticsService().logTabSwitched('arts');
    closeAxon();
  }

  Future<void> openConversation(ConversationManager manager) async {
    final interaction = _axonInteraction;
    _forceCloseKeyboard();

    // CRITICAL FIX: Set loading state synchronously NO MATTER WHAT!
    // If we await CoreServices *before* setting this, the UI stays 'false' and renders the EmptyScreen
    // while the heavy initialization is happening in the background!
    context.read<ConversationProvider>().setLoadingMessages(true);
    _updateCurrentView(MainScreenView.chat);

    await context.read<AppInitializer>().onCoreServicesReady;

    if (!mounted) return;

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

  void startNewConversation({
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

      if (restoreDefaultModel) {
        await session.initializeDefaultSession();
      }

      if (!mounted || interaction != _axonInteraction) return;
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

  Future<void> startChatWithModel(ModelEntity model) {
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

  int _getCurrentViewIndex() {
    switch (_currentView) {
      case MainScreenView.chat:
        return 0;
      case MainScreenView.library:
        return 1;
      case MainScreenView.news:
        return 2;
      case MainScreenView.create:
        return 3;
      case MainScreenView.arts:
        return 4;
      case MainScreenView.roleplay:
        return 5;
      case MainScreenView.documents:
        return 6;
      case MainScreenView.tasks:
        return 7;
      case MainScreenView.plugins:
        return 8;
      case MainScreenView.space:
        return 9;
    }
  }

  Widget _buildCurrentScreenWidget() {
    // Mount each tab on demand. Keep visited tabs alive across transitions.
    return FadeIndexedStack(
      key: _tabsKey,
      cover:_axonController, transient:const {8,9},
      index: _getCurrentViewIndex(),
      children: [
        // Index 0: Chat
        RepaintBoundary(
          child: ErrorBoundary(child: ChatController(key: chatScreenKey)),
        ),
        // Index 1: Library
        RepaintBoundary(child: LibraryScreen(key: libraryScreenKey)),
        // Index 2: News
        const RepaintBoundary(child: NewsScreen()),
        // Index 3: Create AI
        // PERF: Selector guards rebuilds — only fires when model list length
        // changes, not on every ModelCatalogProvider notification.
        RepaintBoundary(
          child: Selector<ModelCatalogProvider, List<ModelEntity>>(
            selector: (_, catalog) => catalog.allModels,
            shouldRebuild: (prev, next) => prev.length != next.length,
            builder: (context, models, _) =>
                ModelCreationHost(availableBaseModels: models),
          ),
        ),
        // Index 4: Arts
        const RepaintBoundary(child: ArtsScreen()),
        // Index 5: Roleplay / Discover
        const RepaintBoundary(child: DiscoverScreen()),
        // Index 6: Documents
        const RepaintBoundary(child: DocumentLibraryScreen()),
        // Index 7: Tasks and local reminders
        const RepaintBoundary(child: TasksScreen()),
        if (_pluginUid != null)
          RepaintBoundary(
            child: PluginPage(
              key: ValueKey(_pluginUid),
              api: PluginClient(_pluginUid!),
            ),
          )
        else
          const SizedBox.shrink(),
        const RepaintBoundary(child: SpacePage()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.sizeOf(context);
    final screenWidth = mediaQuery.width;
    if (SidebarPane.fits(mediaQuery) && _axonIsPresent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && SidebarPane.fits(MediaQuery.sizeOf(context))) {
          _axonController.value = 0;
        }
      });
    }
    final screenHeight = mediaQuery.height;
    // Phones use the full width; tablets retain context beside a compact drawer.
    final double standardAxonWidth = screenWidth < CortexDesign.expanded
        ? screenWidth
        : CortexDesign.drawerWidth(screenWidth);

    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;
    final double directionMultiplier = isRtl ? -1.0 : 1.0;

    final dividerColor = Theme.of(context).dividerColor;
    final gradientColors = _getGradientColors(dividerColor);

    // PERFORMANCE: If another screen (like Login or a modal) is pushed on top of MainScreen,
    // prevent MainScreen from receiving viewInsets. This stops 5 tabs from relayouting
    // simultaneously in the background when the keyboard opens on the top screen!
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;

    if (!isCurrentRoute && !StartupVisibility.coveredOf(context)) {
      _launchConsumed = true;
    }
    return Listener(
      onPointerDown: (_) {
        _launchConsumed = true;
        ++_keyboardOpenGeneration;
      },
      child: Builder(
        builder: (context) {
          // The subtree root must keep the same widget type whether or not a
          // route/dialog is pushed on top of MainScreen. Swapping between a bare
          // subtree and a MediaQuery-wrapped one (as this used to do) tears the
          // entire main content down and rebuilds it on every route push/pop:
          // the Axon list lost its state (blank while renaming), the chat
          // composer lost its FocusNode/controller/expansion (controls vanished
          // around feature toggles) and GlobalKeyed subtrees were reparented
          // through the fresh tree (tripping semantics/render reparenting
          // assertions). Keeping a permanent MediaQuery wrapper and varying only
          // its data preserves the original isolation: while another route owns
          // the keyboard, viewInsets are zeroed so the background tabs do not
          // relayout. Because the zeroed data is otherwise identical to the
          // previous frame's, dependents are not even notified while the top
          // route's keyboard animates.
          final MediaQueryData mediaQueryData = isCurrentRoute
              ? MediaQuery.of(context)
              : MediaQuery.of(context).copyWith(viewInsets: EdgeInsets.zero);
          return MediaQuery(
            data: mediaQueryData,
            child: _buildMainContent(
              context,
              screenWidth,
              screenHeight,
              standardAxonWidth,
              isRtl,
              directionMultiplier,
              gradientColors,
            ),
          );
        },
      ),
    );
  }

  Widget _buildMainContent(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    double standardAxonWidth,
    bool isRtl,
    double directionMultiplier,
    List<Color> gradientColors,
  ) {
    final pinned = SidebarPane.fits(Size(screenWidth, screenHeight));
    return Title(
      title: 'Cortex',
      color: AppColors.background,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, dynamic _) async {
          if (didPop) return;

          if (_isSearchFocused) {
            if (_searchModeController.value > 0.1) {
              _searchModeController.reverse();
            } else {
              FocusManager.instance.primaryFocus?.unfocus();
              setState(() => _isSearchFocused = false);
            }
            return;
          }

          if (_axonController.value > 0.0) {
            closeAxon();
            return;
          }

          if (_currentView != MainScreenView.chat) {
            _updateCurrentView(MainScreenView.chat);
            return;
          }

          if (MediaQuery.viewInsetsOf(context).bottom > 0) {
            _forceCloseKeyboard();
            return;
          }

          final ChatControllerState? chatState = chatScreenKey.currentState;
          if (chatState != null) {
            if (!chatState.handleSystemBackPress()) return;
          }

          await SystemNavigator.pop();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          resizeToAvoidBottomInset: false,
          body: Listener(
            onPointerDown: (_) {
              if (!_axonIsPresent) {
                context.read<IntrovertNotificationService>().dismissCurrentNotification();
              }
            },
            child: pinned
                ? Row(
                    children: [
                      SizedBox(
                        width: standardAxonWidth,
                        child: _getAxonWidget(
                          true,
                          _getCurrentViewIndex(),
                          standardAxonWidth,
                          pinned: true,
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (ctx, constraints) => SidebarPane(
                            child: MediaQuery(
                              data: MediaQuery.of(ctx)
                                  .copyWith(size: constraints.biggest),
                              child: _buildCurrentScreenWidget(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : GestureDetector(
                    onHorizontalDragStart: _onDragStart,
                    onHorizontalDragUpdate: _onDragUpdate,
                    onHorizontalDragEnd: _onDragEnd,
                    onHorizontalDragCancel: () {
                      if (screenWidth < CortexDesign.expanded &&
                          !_ignoreDrag &&
                          _axonController.value > 0 &&
                          _axonController.value < 1) {
                        _animateAxonTo(_startedOpen ? 1.0 : 0.0);
                      }
                    },
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _axonController,
                        _elasticController,
                        _searchModeController,
                      ]),
                      child: _buildCurrentScreenWidget(),
                      builder: (context, child) {
                        final double rawValue = _axonController.value;
                        final mainContent = ExcludeFocus(
                          excluding: rawValue > 0,
                          child: child!,
                        );
                        if (screenWidth < CortexDesign.expanded) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              AxonBackdrop(
                                progress: rawValue,
                                child: ExcludeSemantics(
                                  excluding: rawValue > 0,
                                  child: IgnorePointer(
                                    ignoring: rawValue > 0,
                                    child: Column(
                                      children: [
                                        Expanded(child: mainContent),
                                        _buildBottomNavigationBar(context),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              AxonTransition(
                                progress: rawValue,
                                surface: AppColors.background,
                                child: _getAxonWidget(
                                  rawValue > 0,
                                  _getCurrentViewIndex(),
                                  screenWidth,
                                ),
                              ),
                            ],
                          );
                        }
                        final double searchValue = Curves.easeInOutCubic
                            .transform(_searchModeController.value);

                        final double visibleAxonWidth =
                            standardAxonWidth + _elasticWidth;
                        final double currentAxonWidth =
                            visibleAxonWidth +
                            ((screenWidth - visibleAxonWidth) * searchValue);

                        final double axonOpenOffset =
                            (standardAxonWidth * rawValue) + _elasticWidth;
                        final double searchOffset =
                            (screenWidth - axonOpenOffset) * searchValue;

                        final double mainScreenX =
                            (axonOpenOffset + searchOffset) *
                            directionMultiplier;

                        final double axonReveal = Curves.easeInOutCubic
                            .transform(rawValue.clamp(0.0, 1.0).toDouble());
                        final double axonBlur = 9.0 * (1.0 - axonReveal);
                        double axonParallaxX =
                            -(standardAxonWidth * 0.3) * (1.0 - axonReveal);
                        if (searchValue > 0) {
                          axonParallaxX = axonParallaxX * (1.0 - searchValue);
                        }
                        axonParallaxX *= directionMultiplier;

                        return Stack(
                          children: [
                            // --- LAYER 1: Axon (Sidebar) ---
                            IgnorePointer(
                              ignoring: axonReveal < 0.75,
                              child: Opacity(
                                opacity: axonReveal,
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: axonBlur,
                                    sigmaY: axonBlur,
                                  ),
                                  child: Transform.translate(
                                    offset: Offset(axonParallaxX, 0),
                                    child: SizedBox(
                                      width: currentAxonWidth,
                                      height: screenHeight,
                                      child: Stack(
                                        children: [
                                          Align(
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: _getAxonWidget(
                                              rawValue > 0.0,
                                              _getCurrentViewIndex(),
                                              standardAxonWidth,
                                            ),
                                          ),
                                          if (rawValue < 1.0)
                                            IgnorePointer(
                                              child: Container(
                                                color: Colors.black.withValues(
                                                  alpha:
                                                      0.25 * (1.0 - rawValue),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // --- LAYER 2: MAIN SCREEN (Front) ---
                            // No scaling, rounding, or darkening — only translate.
                            Transform.translate(
                              offset: Offset(mainScreenX, 0),
                              child: Container(
                                clipBehavior: Clip.hardEdge,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  boxShadow: [
                                    if (rawValue > 0)
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.2 * rawValue,
                                        ),
                                        blurRadius: 30,
                                        spreadRadius: -5,
                                        offset: Offset(
                                          -15 * directionMultiplier,
                                          0,
                                        ),
                                      ),
                                  ],
                                ),
                                // PERFORMANCE: Removed MediaQuery wrapper that caused
                                // ~60 rebuilds per keyboard animation. resizeToAvoidBottomInset
                                // is already false; scroll button reads keyboard height in its
                                // own isolated AnimatedBuilder (view.dart:370).
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        children: [
                                          mainContent,
                                          Align(
                                            alignment: isRtl
                                                ? Alignment.centerRight
                                                : Alignment.centerLeft,
                                            child: Container(
                                              width: 1.0,
                                              height:
                                                  (screenHeight * 0.6) *
                                                  rawValue,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: gradientColors,
                                                  stops: const [
                                                    0.0,
                                                    0.3,
                                                    0.7,
                                                    1.0,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (rawValue > 0 && searchValue == 0)
                                            GestureDetector(
                                              onTap: closeAxon,
                                              behavior:
                                                  HitTestBehavior.translucent,
                                              child: Container(
                                                color: Colors.transparent,
                                                width: double.infinity,
                                                height: double.infinity,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    _buildBottomNavigationBar(context),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    return const SizedBox.shrink();
  }
}
