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
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:flutter/foundation.dart';

import '../messages/skeleton.dart';
import 'default/view.dart';
import 'widgets/voice.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  ChatViewState createState() => ChatViewState();
}

class ChatViewState extends State<ChatView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // --- Core Controllers ---
  final ScrollController scrollController = ScrollController();
  final GlobalKey _bottomPanelKey = GlobalKey();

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
  static const Duration _keyboardRetryDelay = Duration(milliseconds: 240);

  String? _lastActiveOfflineModelId;
  int _keyboardFocusGeneration = 0;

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
  void requestKeyboardFocus({
    int delayMs = 150,
    int maxRetries = 8,
    int? retryDelayMs,
  }) {
    if (!mounted) return;

    // Voice Mode owns the screen: no keyboard-focus chain may open the
    // composer over the voice overlay. Bumping the generation kills any
    // retry chain this call would start, and the per-attempt check below
    // aborts chains scheduled before the overlay appeared.
    if (_inputProvider.isVoiceModeActive) {
      _keyboardFocusGeneration++;
      return;
    }

    final int generation = ++_keyboardFocusGeneration;
    final Duration initialDelay = Duration(milliseconds: delayMs);
    final Duration retryDelay = retryDelayMs == null
        ? _keyboardRetryDelay
        : Duration(milliseconds: retryDelayMs);

    void attemptFocus(int attempt) {
      if (!mounted || generation != _keyboardFocusGeneration) return;

      // A voice session may have started after this chain was scheduled —
      // abort instead of fighting the voice overlay for the keyboard.
      if (_inputProvider.isVoiceModeActive) {
        debugPrint("[KeyboardFocus] Aborted: voice mode is active.");
        return;
      }

      // Akıllı iptal mekanizması: Eğer klavye zaten açıksa (viewInsets.bottom > 0),
      // daha fazla denemeyi durdur. Bu, kullanıcının klavyeyi bilerek kapattığı
      // durumlarda klavyenin inatla geri açılmasını engeller.
      try {
        final double keyboardHeight = View.of(context).viewInsets.bottom;
        if (keyboardHeight > 0) {
          debugPrint(
            "[KeyboardFocus] Success! Keyboard is open on attempt $attempt.",
          );
          return;
        }
      } catch (_) {}

      debugPrint("[KeyboardFocus] Attempt $attempt to show keyboard.");
      editService.requestFocus();

      // Tekrarlar yalnızca istek hiç oturmamışken (alan henüz hazır değil,
      // odak hiç verilmedi) için var. Odak bir kez verildiyse işimiz bitti:
      // klavye o noktadan sonra kapalıysa bunu kullanıcı (veya sistem)
      // yapmıştır ve yeni bir istek klavyeyi tam olarak zorla geri açar —
      // kullanıcıya direniyormuş gibi görünen davranış budur. Tek bir
      // başarılı istek zinciri bitirmek için yeterlidir.
      if (editService.hasFocus) {
        debugPrint("[KeyboardFocus] Focus granted on attempt $attempt; done.");
        return;
      }

      if (attempt < maxRetries) {
        Future.delayed(retryDelay, () {
          attemptFocus(attempt + 1);
        });
      }
    }

    // İlk denemeyi başlat
    Future.delayed(initialDelay, () {
      attemptFocus(1);
    });
  }

  /// Cancels delayed focus retries when the main navigator switches away from
  /// chat. The chat screen stays mounted inside FadeIndexedStack, so relying
  /// on dispose() is insufficient and can make an offstage input request focus
  /// while another screen is laying out.
  void cancelPendingKeyboardFocus() {
    _keyboardFocusGeneration++;
  }

  @override
  Widget build(BuildContext context) {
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

    // By reading viewInsets.bottom, we get the exact keyboard height.
    // Without native Edge-to-Edge window animation, this updates instantly.
    // We then smoothly animate this change via AnimatedPadding.
    // PERFORMANCE: To prevent the ENTIRE ChatView from rebuilding 60fps
    // during the keyboard animation, we ONLY read viewInsets inside a Builder.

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
          child: Column(
            children: [
              const TtsPlayerOverlay(),
              Expanded(
                child: _buildMainContent(
                  isLoadingMessages,
                  isMessagesEmpty,
                  isVoiceModeActive,
                  isVoiceOverlayExpanded,
                ),
              ),
            ],
          ),
        ),
        _buildBottomFog(screenHeight),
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
        body: Builder(
          builder: (context) {
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
            return AnimatedPadding(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(bottom: bottomInset),
              child: mainStack,
            );
          },
        ),
      ),
    );
  }

  Widget _buildMainContent(
    bool isLoading,
    bool isEmpty,
    bool isVoiceMode,
    bool isVoiceExpanded,
  ) {
    // Voice Mode V2: the conversation STAYS visible in compact mode — the
    // orb floats above the composer over live chat. Only the fullscreen
    // expansion recedes it slightly, and the orb's own backdrop dims it.
    final targetScale = isVoiceMode && isVoiceExpanded ? 0.96 : 1.0;
    final targetOpacity = isVoiceMode && isVoiceExpanded ? 0.35 : 1.0;
    return AnimatedScale(
      scale: targetScale,
      duration: const Duration(milliseconds: 300),
      curve: isVoiceExpanded ? Curves.easeInBack : Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: targetOpacity,
        duration: const Duration(milliseconds: 300),
        child: AnimatedBuilder(
          animation: _combinedLayoutNotifier,
          builder: (context, _) {
            // Briefings are pure overlays: the message area reserves room for
            // the input panel only and lets a briefing draw on top of it, so
            // no briefing may ever shift the chat up. (The scroll-down button
            // still dodges a visible briefing via the combined height.)
            final bottomPadding =
                bottomPanelHeightNotifier.value +
                MediaQuery.paddingOf(context).bottom;
            if (isLoading) {
              return const MessageListSkeleton(key: ValueKey('skeleton'));
            }
            if (isEmpty) {
              return ChatEmptyState(
                key: const ValueKey('empty'),
                bottomPadding: bottomPadding,
              );
            }
            return ChatMessageList(
              key: const ValueKey('list'),
              scrollController: scrollController,
              editService: editService,
              bottomPadding: bottomPadding,
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomFog(double screenHeight) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Container(
          height: screenHeight * 0.05,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                AppColors.background,
                AppColors.background.withValues(alpha: 0.8),
                AppColors.background.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel(double bottomSafe) {
    // The composer STAYS MOUNTED in Voice Mode — the compact orb anchors to
    // its top edge (VoiceSessionOverlay tracks the live panel height), so it
    // must never slide away. The fullscreen expansion morphs the capsule
    // from inside the composer widgets themselves.
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        bottom: true,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _updateBottomPanelHeight(),
            );
            return true;
          },
          child: SizeChangedLayoutNotifier(
            child: SizedBox(
              key: _bottomPanelKey,
              width: double.infinity,
              child: ChatInputPanel(
                editService: editService,
                scrollService: _scrollService,
                editPanelController: editPanelController,
                slideAnimation: slideAnimation,
                fadeAnimation: fadeAnimation,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBriefingOverlay(double bottomSafe, bool isVoiceMode) {
    // The briefing must track the panel's live height: opening edit mode
    // grows the panel over 300ms and SizeChangedLayoutNotifier reports every
    // frame, so this AnimatedBuilder keeps the briefing gliding up in
    // lockstep with the banner — reading the notifier once would freeze the
    // bottom offset at the last full rebuild and let the newly opened edit
    // banner slide straight under the briefing. Only the briefing moves:
    // the chat content keeps its own padding rule (see _buildMainContent).
    //
    // Voice Mode moves the briefing slightly DOWN and fades it out quickly
    // (instead of unmounting it cold): the panel slides under the composer
    // zone without ever colliding with it, and restores with the reverse
    // animation on exit. The shared premium funnel is wired once here for
    // every briefing the composer can show. The layout reserve is still
    // cleared instantly while voice mode is open (see build), so the
    // scroll-down button never dodges a phantom briefing.
    return AnimatedBuilder(
      animation: bottomPanelHeightNotifier,
      builder: (context, _) {
        return Positioned(
          left: 16,
          right: 16,
          bottom:
              bottomPanelHeightNotifier.value +
              bottomSafe +
              _briefingBottomOffset,
          child: IgnorePointer(
            ignoring: isVoiceMode,
            child: AnimatedSlide(
              offset: isVoiceMode ? const Offset(0, 0.22) : Offset.zero,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeIn,
              child: AnimatedOpacity(
                opacity: isVoiceMode ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 180),
                child: _BriefingOverlayWrapper(
                  onPremiumTap: () => openNextSubscriptionStep(context),
                  onVisibleHeightChanged: (h) {
                    // A briefing that is fading out under Voice Mode must not
                    // reserve layout space for its dying height.
                    if (isVoiceMode) return;
                    if (briefingVisibleHeightNotifier.value != h) {
                      briefingVisibleHeightNotifier.value = h;
                    }
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildScrollDownButton(
    bool isVoiceMode,
    double bottomSafe,
    double screenWidth,
    double screenHeight,
  ) {
    return AnimatedBuilder(
      animation: _combinedLayoutNotifier,
      builder: (context, _) {
        final combined =
            bottomPanelHeightNotifier.value +
            briefingVisibleHeightNotifier.value +
            _briefingBottomOffset +
            bottomSafe;
        return _scrollService.buildScrollDownButton(
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          bottomPanelHeight: combined,
          showScrollDownButton: showScrollDownButtonNotifier.value,
          isKeyboardOpen: false,
          keyboardHeight: 0.0,
          slideOffset: isVoiceMode ? const Offset(0, 2) : Offset.zero,
        );
      },
    );
  }
}

/// Mounts the Voice Mode overlay for its whole life INCLUDING the exit
/// animation: `InputProvider.isVoiceModeActive` flips off the moment the
/// user exits, and the overlay still needs a few hundred milliseconds to
/// fade/scale away before being unmounted.
class _VoiceOverlayHost extends StatefulWidget {
  const _VoiceOverlayHost({
    required this.active,
    required this.panelHeight,
    required this.bottomSafe,
  });

  final bool active;
  final ValueListenable<double> panelHeight;
  final double bottomSafe;

  @override
  State<_VoiceOverlayHost> createState() => _VoiceOverlayHostState();
}

class _VoiceOverlayHostState extends State<_VoiceOverlayHost> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _shown = widget.active;
  }

  @override
  void didUpdateWidget(_VoiceOverlayHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_shown) {
      setState(() => _shown = true);
    }
    // Deactivation does NOT hide the host: the overlay animates itself out
    // and calls back here through [VoiceSessionOverlay.onExited].
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    return VoiceSessionOverlay(
      active: widget.active,
      panelHeight: widget.panelHeight,
      bottomSafe: widget.bottomSafe,
      onExited: () {
        if (mounted) setState(() => _shown = false);
      },
    );
  }
}

class _BriefingOverlayWrapper extends StatelessWidget {
  final ValueChanged<double>? onVisibleHeightChanged;
  final VoidCallback? onPremiumTap;

  const _BriefingOverlayWrapper({
    this.onVisibleHeightChanged,
    this.onPremiumTap,
  });

  bool _usesDynamicChatAllowance(ModelEntity? model, bool isDynamicChat) {
    if (isDynamicChat || model == null) return true;

    final baseModelId = model.baseModelId?.trim().toLowerCase();
    return baseModelId == 'dynamic' || baseModelId == 'cortex/auto';
  }

  @override
  Widget build(BuildContext context) {
    final creditsManager = context.read<CreditsManager>();
    final modelService = context.read<ModelService>();
    final session = context.watch<ChatSessionProvider>();
    final conv = context.watch<ConversationProvider>();
    final input = context.read<InputProvider>();
    final appInitializer = context.watch<AppInitializer>();
    final userProvider = context.watch<UserProvider>();

    final langCode = Localizations.localeOf(context).languageCode;

    final isOffline = !Utils.isServerSideModel(
      session.modelId,
      langCode: langCode,
      modelService: modelService,
    );

    final isDownloaded =
        context
            .read<ModelLocalStateProvider>()
            .downloadCompleted[session.modelId] ??
        false;
    final modelMissing = !session.isDynamicChat && isOffline && !isDownloaded;

    final isLimitExceeded =
        session.chatLimitManager?.isLimitExceeded(conv.messages) ?? false;

    final currentModel = session.selectedModel;
    final usesDynamicChatAllowance = _usesDynamicChatAllowance(
      currentModel,
      session.isDynamicChat,
    );
    final isVideoModel =
        currentModel != null &&
        (currentModel.outputs['video'] == true ||
            currentModel.category == 'video');

    bool isCurrentModelFal = false;
    if (session.modelId != null) {
      try {
        final model = modelService.getPreciseModelData(
          session.modelId!,
          langCode: langCode,
        );
        final isImageOutput =
            model.outputs['image'] == true || model.category == 'image';
        // Image generation may use the server's alternate providers, so Fal
        // maintenance should not block the fallback route for image models.
        isCurrentModelFal =
            model.source.toLowerCase() == 'fal' && !isImageOutput;
      } catch (_) {}
    }

    return AnimatedBuilder(
      animation: creditsManager.totalCreditsNotifier,
      builder: (context, _) {
        final totalCredits = creditsManager.totalCreditsNotifier.value;
        return BriefingOverlay(
          availableCredits: totalCredits,
          debtFloor: creditsManager.debtFloor,
          renewalAt: creditsManager.nextDailyRenewal(),
          photoSelected: input.hasAttachments,
          isOfflineModel: isOffline,
          modelMissing: modelMissing,
          limitReached: isLimitExceeded,
          isStorageSufficient: session.isStorageSufficient,
          isPremiumModel: usesDynamicChatAllowance
              ? false
              : session.isCurrentModelPremium,
          isVideoModel: usesDynamicChatAllowance ? false : isVideoModel,
          isSubscribed: session.isUserSubscribed,
          userTier: userProvider.subscription.effectiveTier,
          isDynamicChat: usesDynamicChatAllowance,
          isSearchEnabled: input.enableWebSearch,
          isFalOffline: appInitializer.isFalOffline && isCurrentModelFal,
          isUserStateReady: userProvider.isUserStateReady,
          conversationId: conv.conversationID,
          inappropriate: false,
          onVisibleHeightChanged: onVisibleHeightChanged,
          onPremiumTap: onPremiumTap,
        );
      },
    );
  }
}
