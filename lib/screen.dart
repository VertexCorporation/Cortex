import 'package:cortex/notifications/extrovert/service.dart';
import 'package:cortex/analytics/journey.dart';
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

part 'screen/navigation.dart';
part 'screen/gestures.dart';
part 'screen/conversations.dart';
part 'screen/layout.dart';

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

  bool get libraryVisible => _currentView == MainScreenView.library;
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
  bool _authFocusPending = false;
  void returnToChat({bool focus = false}) {
    if (!mounted) return;
    _updateCurrentView(MainScreenView.chat);
    closeAxon();
    _authFocusPending = focus;
    if (focus) setState(() {});
  }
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
  late final _backPreview = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  DraftBackTarget? _draftGesture;
  DraftBackTarget? _edgeDraft;
  double _edgeProgress = 0;

  bool _axonGesture = false;
  bool _tabGesture = false;

  void _finishTabBack(bool commit) {
    _tabGesture = false;
    final from = _currentView;
    _backPreview.animateTo(commit ? 1 : 0, curve: Curves.easeOutCubic).then((_) {
      if (!mounted) return;
      if (commit && from == _currentView && ModalRoute.isCurrentOf(context) == true) {
        _updateCurrentView(MainScreenView.chat);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_tabGesture) _backPreview.reset();
      });
    });
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (!mounted || ModalRoute.isCurrentOf(context) != true ||
        _isSearchFocused || _axonController.isAnimating ||
        _backPreview.isAnimating) return false;
    if (_currentView == MainScreenView.chat && _axonController.value == 0) {
      _draftGesture = context.read<InputProvider>().draftBack;
      if (_draftGesture != null) return true;
    }
    if (backEvent.isButtonEvent || MediaQuery.viewInsetsOf(context).bottom > 0) return false;
    _axonGesture = axonOwnsBack(_axonController);
    _tabGesture = _axonController.value == 0 && _currentView != MainScreenView.chat;
    return _axonGesture || _tabGesture;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    final p = backEvent.progress.clamp(0.0, 1.0);
    _draftGesture?.previewDraftBack(p);
    if (_axonGesture) _axonController.value = 1 - .98 * p;
    if (_tabGesture) _backPreview.value = p;
  }

  @override
  void handleCancelBackGesture() {
    _draftGesture?.finishDraftBack(false);
    _draftGesture = null;
    if (_axonGesture) _animateAxonTo(1);
    if (_tabGesture) _finishTabBack(false);
    _axonGesture = false;
  }

  @override
  void handleCommitBackGesture() {
    if (ModalRoute.isCurrentOf(context) != true) {
      handleCancelBackGesture();
      return;
    }
    _draftGesture?.finishDraftBack(true);
    _draftGesture = null;
    if (_axonGesture) closeAxon();
    if (_tabGesture) _finishTabBack(true);
    _axonGesture = false;
  }
  final _drawerKey = GlobalKey();
  bool _cachedPinned = false;
  Widget? _cachedAxonWidget;
  bool _cachedAxonIsOpen = false;
  int _cachedAxonActiveTab = -1;
  double? _cachedAxonWidth;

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
      journeyEvent('chat_frame_ready');
      context.read<ExtrovertNotificationService?>()?.refreshReviews().ignore();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ModelCatalogProvider>().initialize(context: context);
      context.read<ModelLocalStateProvider>().initialize(context: context);
      context.read<AppInitializer>().onCoreServicesReady.then((_) {
        if (mounted) warmPluginCatalog(Localizations.localeOf(context).languageCode);
      });
    });
  }

  @override
  void dispose() {
    ChatActions.instance.detach(_handleChatAction);
    WidgetsBinding.instance.removeObserver(this);
    _backPreview.dispose();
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
  }

  void greetingReady() {
    _tryLaunchFocus();
  }

  // --- DRAWER & GESTURE LOGIC ---

  void toggleAxon() => _navigationToggleAxon();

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

  // --- DRAWER & GESTURE LOGIC (RTL ADAPTED) ---
  bool _startedOpen = false;

  void switchToLibrary({bool pulse = false}) =>
      _navigationSwitchToLibrary(pulse: pulse);

  void openNewsScreen() => _navigationOpenNewsScreen();

  void switchToCreate() => _navigationSwitchToCreate();

  void openRoleplayScreen() => _navigationOpenRoleplayScreen();

  void openArtsScreen() {
    _forceCloseKeyboard();
    _updateCurrentView(MainScreenView.arts);
    AnalyticsService().logTabSwitched('arts');
    closeAxon();
  }

  Future<void> openConversation(ConversationManager manager) =>
      _conversationsOpenConversation(manager);

  void startNewConversation({
    File? attachment,
    bool imageAttachment = false,
    String? removalPrompt,
    bool closeSidebar = true,
    bool autoFocus = false,
    bool restoreDefaultModel = true,
    bool preserveVoiceMode = false,
  }) => _conversationsStartNewConversation(
    attachment: attachment,
    imageAttachment: imageAttachment,
    removalPrompt: removalPrompt,
    closeSidebar: closeSidebar,
    autoFocus: autoFocus,
    restoreDefaultModel: restoreDefaultModel,
    preserveVoiceMode: preserveVoiceMode,
  );

  Future<void> startChatWithModel(ModelEntity model) =>
      _conversationsStartChatWithModel(model);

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

    final covered = StartupVisibility.coveredOf(context);
    if (isCurrentRoute && !covered && _authFocusPending) {
      _authFocusPending = false;
      _launchConsumed = true;
      if (Pref.keyboard.enabled) _requestChatKeyboardFocus();
    }
    if (!isCurrentRoute && !covered) {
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

  Widget _buildBottomNavigationBar(BuildContext context) {
    return const SizedBox.shrink();
  }

  void _updateView(void Function() change) => setState(change);
}
