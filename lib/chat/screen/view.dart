import 'widgets/chat_fade.dart';
import 'package:cortex/chat/flux.dart';
import 'package:cortex/chat/services/read.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/main.dart' show mainScreenKey;
import 'package:cortex/sync/controller.dart';
import 'widgets/chat_pull.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/design.dart';
// lib/chat/view.dart

import 'package:cortex/chat/screen/widgets/bottom/bottom.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/briefing.dart';
import 'package:cortex/chat/screen/widgets/list.dart';
import 'package:cortex/chat/screen/widgets/player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/edit.dart';
import 'package:cortex/chat/services/regenerate.dart';
import 'package:cortex/chat/services/scroll.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/chat/services/offline.dart';
import 'package:cortex/initialization.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/library/providers/local.dart';
import 'package:cortex/funds/routing.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:flutter/foundation.dart';

import '../messages/skeleton.dart';
import 'default/view.dart';
import 'widgets/voice.dart';

part 'view/overlays.dart';
part 'view/layout.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  ChatViewState createState() => ChatViewState();
}

class ChatViewState extends State<ChatView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _fade = GlobalKey<ChatFadeState>();

  void openNewChat() {
    final conversation = context.read<ConversationProvider>();
    final id = conversation.conversationID;
    _fade.currentState?.replace(() {
      if (mounted && conversation.conversationID == id) {
        mainScreenKey.currentState?.startNewConversation(closeSidebar: false, autoFocus: true);
      }
    });
  }

  // --- Core Controllers ---
  final ScrollController scrollController = ScrollController();
  final GlobalKey _bottomPanelKey = IntrovertNotificationService.composer;

  // --- Animations ---
  late AnimationController editPanelController;
  late Animation<Offset> slideAnimation;
  late Animation<double> fadeAnimation;

  // --- Services ---
  late final EditService editService;
  late final ScrollService _scrollService;
  late final OfflineService _offlineService;
  late final ModelService _modelService;

  final ValueNotifier<bool> showScrollDownButtonNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<double> bottomPanelHeightNotifier = ValueNotifier<double>(
    0.0,
  );
  final ValueNotifier<double> briefingVisibleHeightNotifier =
      ValueNotifier<double>(0.0);
  late final Listenable _combinedLayoutNotifier;

  // Constants
  static const double _briefingBottomOffset = 8.0;

  String? _lastActiveOfflineModelId;

  // Cached references for dispose cleanup (avoid context.read in dispose)
  late final InputProvider _inputProvider;
  late final ChatSessionProvider _sessionProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _scrollService = context.read<ScrollService>();
    _offlineService = context.read<OfflineService>();
    _modelService = context.read<ModelService>();
    final sessionProvider = context.read<ChatSessionProvider>();
    final conversationProvider = context.read<ConversationProvider>();
    _inputProvider = context.read<InputProvider>();

    _scrollService.setController(scrollController);
    _scrollService.attachListener(
      notifier: showScrollDownButtonNotifier,
      messageCountProvider: () => conversationProvider.messages.length,
    );

    editPanelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );

    slideAnimation = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: editPanelController, curve: Curves.easeOut),
        );

    // The banner dissolves in and out alongside its slide — one clock, two
    // effects — so it never pops on or blinks off at either end of the ride.
    fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: editPanelController, curve: Curves.easeOut),
    );

    // Initialize EditService. Note: The actual TextEditingController is provided
    // by the ChatInputPanel later via updateControllers.
    editService = EditService(
      inputProvider: context.read<InputProvider>(),
      conversationProvider: context.read<ConversationProvider>(),
      regenerateService: context.read<RegenerateService>(),
      scrollService: context.read<ScrollService>(),
      controller: TextEditingController(),
      focusNode: FocusNode(),
      panelController: editPanelController,
    );

    _combinedLayoutNotifier = Listenable.merge([
      showScrollDownButtonNotifier,
      bottomPanelHeightNotifier,
      briefingVisibleHeightNotifier,
    ]);

    // Cache session provider and add listener for model changes
    _sessionProvider = sessionProvider;
    _sessionProvider.addListener(_onSessionModelChange);
    _handleModelChange(sessionProvider);

    // CRITICAL: Sync editPanelController with InputProvider's isEditingMode
    // This ensures the edit panel hides when resetInputState() is called
    // Cache reference for safe disposal (can't use context.read in dispose)
    _inputProvider.addListener(_syncEditPanelWithProvider);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateBottomPanelHeight();
        _scrollService.jumpToBottom();
      }
    });
  }

  /// Syncs the edit panel animation controller with InputProvider state.
  /// When isEditingMode becomes false externally (e.g., via resetInputState),
  /// the edit panel animation is reversed to hide it.
  void _syncEditPanelWithProvider() {
    if (!mounted) return;

    if (!_inputProvider.isEditingMode &&
        editPanelController.status != AnimationStatus.dismissed &&
        editPanelController.status != AnimationStatus.reverse) {
      editPanelController.reverse();
    }
  }

  /// Called when ChatSessionProvider notifies listeners (model may have changed).
  void _onSessionModelChange() {
    if (!mounted) return;
    _handleModelChange(_sessionProvider);
  }

  void _handleModelChange(ChatSessionProvider session) {
    // FIX: Hide scroll button when switching models/chats
    _scrollService.hideButtonImmediately();

    final langCode = session.getLocale().languageCode;
    final newModelId = session.modelId;
    final newModelPath = session.modelPath;

    if (_lastActiveOfflineModelId == newModelId) return;

    // Release old model if switching
    if (_lastActiveOfflineModelId != null &&
        _lastActiveOfflineModelId != newModelId) {
      _offlineService.releaseModel();
    }

    final isNewModelOffline =
        newModelId != null &&
        !Utils.isServerSideModel(
          newModelId,
          langCode: langCode,
          modelService: _modelService,
        );

    if (isNewModelOffline) {
      _inputProvider.setFeatureMode(ChatInputMode.offline);
    } else {
      if (_inputProvider.featureMode == ChatInputMode.offline) {
        _inputProvider.clearFeatureMode();
      }
    }

    if (isNewModelOffline && newModelPath != null && newModelPath.isNotEmpty) {
      _offlineService.cacheModel(newModelPath);
      _lastActiveOfflineModelId = newModelId;
    } else {
      _lastActiveOfflineModelId = null;
    }
  }

  void _updateBottomPanelHeight() {
    final RenderBox? box =
        _bottomPanelKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      final newHeight = box.size.height;
      if (bottomPanelHeightNotifier.value != newHeight) {
        bottomPanelHeightNotifier.value = newHeight;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollService.updateButtonVisibility();
        });
      }
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollService.updateButtonVisibility();
      _updateBottomPanelHeight();
    });
  }

  @override
  void dispose() {
    // Remove listeners to prevent memory leaks
    _inputProvider.removeListener(_syncEditPanelWithProvider);
    _sessionProvider.removeListener(_onSessionModelChange);

    WidgetsBinding.instance.removeObserver(this);
    scrollController.dispose();
    editPanelController.dispose();
    _scrollService.detachListener();
    super.dispose();
  }

  void cancelAnyActiveEdit() {
    if (mounted && context.read<InputProvider>().isEditingMode) {
      editService.cancelEditingMode();
    }
  }

  /// Requests keyboard focus on the chat input field.
  /// Uses EditService's focus node which is always synced with ChatInputPanel's.
  void requestKeyboardFocus() {
    if (!mounted ||
        _inputProvider.isVoiceModeActive ||
        editService.hasFocus ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    editService.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    AppColors.watch(context);
    // We isolate rebuilds by using context.select instead of context.watch
    final isLoadingMessages = context.select<ConversationProvider, bool>(
      (c) => c.isLoadingMessages,
    );
    final isMessagesEmpty = context.select<ConversationProvider, bool>(
      (c) => c.messages.isEmpty,
    );

    final isVoiceModeActive = context.select<InputProvider, bool>(
      (p) => p.isVoiceModeActive,
    );

    // Voice Mode slides the briefing slightly DOWN and fades it out quickly
    // (see _buildBriefingOverlay — the entry choreography: keyboard closes
    // first, the briefing yields, the orb scales in above the composer,
    // and the composer itself stays). The layout reserve is still cleared
    // instantly while voice mode is open — otherwise the scroll-down button
    // keeps dodging a phantom briefing.
    if (isVoiceModeActive && briefingVisibleHeightNotifier.value != 0.0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && briefingVisibleHeightNotifier.value != 0.0) {
          briefingVisibleHeightNotifier.value = 0.0;
        }
      });
    }

    // PERFORMANCE: Use granular MediaQuery accessors that do NOT subscribe
    // to viewInsets changes (keyboard). This prevents the entire ChatView
    // from rebuilding ~60 times during keyboard open/close animation.
    final screenSize = MediaQuery.sizeOf(context);
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    // Voice Mode's fullscreen expansion is watched granularly: the chat
    // content dims behind the orb stage, but in COMPACT mode the
    // conversation stays fully visible — Voice Mode V2 is an overlay over
    // the chat, not a takeover of it.
    final isVoiceOverlayExpanded = context.select<InputProvider, bool>(
      (p) => p.isVoiceOverlayExpanded,
    );

    final mainStack = Stack(
      children: [
        Positioned.fill(
          child: ChatFade(
            key: _fade,
            child: _buildMainContent(
              isLoadingMessages,
              isMessagesEmpty,
              isVoiceModeActive,
              isVoiceOverlayExpanded,
            ),
          ),
        ),
        const Positioned(top: 0, left: 0, right: 0, child: TtsPlayerOverlay()),
        _buildBottomPanel(bottomSafe),
        _buildBriefingOverlay(bottomSafe, isVoiceModeActive),
        _buildScrollDownButton(
          isVoiceModeActive,
          bottomSafe,
          screenWidth,
          screenHeight,
        ),

        _VoiceOverlayHost(
          active: isVoiceModeActive,
          panelHeight: bottomPanelHeightNotifier,
          bottomSafe: bottomSafe,
        ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: KeyboardInset(smoothJumps:true,child: mainStack),
      ),
    );
  }

}
