import 'package:cortex/plugins/catalog.dart' show pluginActivityIcon;
import 'package:cortex/plugins/client.dart';
import 'package:cortex/plugins/model.dart' show PluginTextController;
// lib/chat/parts/bottom.dart

import 'dart:async';
import 'dart:io';

import 'package:cortex/chat/screen/widgets/glow.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/edit.dart';
import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/edit.dart';
import 'package:cortex/chat/services/review.dart';
import 'package:cortex/chat/services/scroll.dart';
import 'package:cortex/chat/services/send.dart';
import 'package:cortex/chat/services/stop.dart';
import 'package:cortex/chat/services/utils.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/library/providers/local.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';

import 'input/input.dart';

class ChatInputPanel extends StatefulWidget {
  final EditService editService;
  final ScrollService scrollService;
  final AnimationController editPanelController;
  final Animation<Offset> slideAnimation;
  final Animation<double> fadeAnimation;

  const ChatInputPanel({
    super.key,
    required this.editService,
    required this.scrollService,
    required this.editPanelController,
    required this.slideAnimation,
    required this.fadeAnimation,
  });

  @override
  State<ChatInputPanel> createState() => _ChatInputPanelState();
}

class _ChatInputPanelState extends State<ChatInputPanel>
    with TickerProviderStateMixin {
  // Local controllers for the InputField
  late final TextEditingController _textController = PluginTextController(
    _inputProvider.pluginDraft,
    icon: (name) => pluginActivityIcon('plugin:$name'),
  );
  final FocusNode _focusNode = FocusNode();
  late final InputProvider _inputProvider;

  // We use a GlobalKey to access InputField state (specifically for button enabling logic)
  final GlobalKey<InputFieldState> _inputFieldKey =
      GlobalKey<InputFieldState>();

  // PERFORMANCE: Cache the CurvedAnimation instead of recreating in build()
  late final Animation<double> _editPanelSizeFactor;

  @override
  void initState() {
    super.initState();
    _inputProvider = context.read<InputProvider>();
    _inputProvider.addListener(_syncGlobalDraft);
    _editPanelSizeFactor = CurvedAnimation(
      parent: widget.editPanelController,
      curve: Curves.easeOut,
    );

    // Update EditService with local controllers so it can manipulate text
    widget.editService.updateControllers(
      controller: _textController,
      focusNode: _focusNode,
    );

    // Initialize from Global Draft
    final draft = _inputProvider.globalDraft;
    if (draft.isNotEmpty) {
      _textController.text = draft;
    }

    // Keep Global Draft synced
    _textController.addListener(() {
      context.read<InputProvider>().updateGlobalDraft(_textController.text);
    });
  }

  void _syncGlobalDraft() {
    if (!mounted || _inputProvider.isEditingMode) return;
    final draft = _inputProvider.globalDraft;
    if (_textController.text == draft) return;
    _textController.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
  }

  @override
  void dispose() {
    _inputProvider.removeListener(_syncGlobalDraft);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // PERFORMANCE: Use context.select with records to only rebuild when
    // the specific fields we need actually change, not on any provider notification.
    final (
      modelId,
      isDynamicChat,
      canHandleImage,
      isStorageSufficient,
      role,
      isCurrentModelPremium,
      isUserSubscribed,
      chatLimitManager,
    ) = context
        .select<
          ChatSessionProvider,
          (String?, bool, bool, bool, String?, bool, bool, dynamic)
        >(
          (s) => (
            s.modelId,
            s.isDynamicChat,
            s.canHandleImage,
            s.isStorageSufficient,
            s.role,
            s.isCurrentModelPremium,
            s.isUserSubscribed,
            s.chatLimitManager,
          ),
        );

    final conversationProvider = context.read<ConversationProvider>();

    final (
      isAttachmentLoading,
      isEditingMode,
      originalMessageText,
      preselectedPhoto,
    ) = context.select<InputProvider, (bool, bool, String?, String?)>((p) {
      final atts = p.attachments;
      final photoPath = atts.isNotEmpty && atts.first.file.path.isNotEmpty
          ? atts.first.file.path
          : null;
      return (
        p.isAttachmentLoading,
        p.isEditingMode,
        p.originalMessageText,
        photoPath,
      );
    });

    final userTier = context.select<UserProvider, SubscriptionTier>(
      (p) => p.subscription.effectiveTier,
    );

    final creditsManager = context.read<CreditsManager>();
    final modelService = context.read<ModelService>();

    final isDownloaded = context.select<ModelLocalStateProvider, bool>(
      (p) => p.downloadCompleted[modelId] ?? false,
    );

    final localizations = AppLocalizations.of(context)!;

    // --- Model Status Checks ---
    final langCode = Localizations.localeOf(context).languageCode;
    final isOffline = !Utils.isServerSideModel(
      modelId,
      langCode: langCode,
      modelService: modelService,
    );

    // Check if model is missing (Only for offline non-dynamic models)
    final modelMissing = !isDynamicChat && isOffline && !isDownloaded;

    final bool isLimitExceeded = context.select<ConversationProvider, bool>((
      c,
    ) {
      return chatLimitManager?.isLimitExceeded(c.messages) ?? false;
    });

    final bool isWaitingForResponse = context
        .select<ConversationProvider, bool>((c) => c.isWaitingForResponse);

    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 300,
          child: const IgnorePointer(child: AmbientGlow()),
        ),
        // Standard Input Panel — Voice Mode V2 is a LAYER over the normal
        // composer, never a takeover: the panel stays mounted and fully
        // visible in voice mode, and the composer's own widgets (input.dart)
        // drive the 3-channel morph — center capsule shrink, left "+" ->
        // Flow, right send -> X. The legacy whole-panel slide/fade is GONE
        // on purpose: hiding the panel here would orphan the compact orb's
        // anchor (view.dart tracks this panel's live height) and make the
        // fullscreen Flow/X controls unreachable.
        SizeChangedLayoutNotifier(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Edit Panel (Slides down when editing)
              SizeTransition(
                sizeFactor: _editPanelSizeFactor,
                axis: Axis.vertical,
                child: EditPanelWidget(
                  slideAnimation: widget.slideAnimation,
                  fadeAnimation: widget.fadeAnimation,
                  onCancel: () {
                    widget.editService.cancelEditingMode();
                    widget.scrollService.updateButtonVisibility();
                  },
                ),
              ),

              // 2. Main Input Field
              // Wrapped in a ValueListenableBuilder so that credit changes
              // (e.g. after account switch) reactively rebuild the input.
              Flexible(
                child: ValueListenableBuilder<int?>(
                  valueListenable: creditsManager.totalCreditsNotifier,
                  builder: (context, totalCredits, _) {
                    final id = context.select<ConversationProvider, String?>(
                      (value) => value.conversationID,
                    );
                    return _ConversationFade(id: id, child: InputField(
                      key: _inputFieldKey,
                      localizations: localizations,
                      isDynamicChatMode: isDynamicChat,
                      isLimitExceeded: isLimitExceeded,
                      isPhotoLoading: isAttachmentLoading,
                      isSending: isWaitingForResponse,
                      canHandleImage: isDynamicChat ? true : canHandleImage,
                      isEditingMode: isEditingMode,
                      originalMessageText: originalMessageText,
                      // Legacy photo support for UI
                      preselectedPhoto: preselectedPhoto != null
                          ? File(preselectedPhoto)
                          : null,
                      isStorageSufficient: isStorageSufficient,
                      modelMissing: modelMissing,
                      role: role,
                      isPremiumModel: isDynamicChat
                          ? false
                          : isCurrentModelPremium,
                      isSubscribed: isUserSubscribed,
                      userTier: userTier,
                      isServerSideModel: Utils.isServerSideModel(
                        modelId,
                        langCode: langCode,
                        modelService: modelService,
                      ),
                      totalCredits: totalCredits,
                      controller: _textController,
                      textFieldFocusNode: _focusNode,

                      // --- Actions ---
                      onSend: () async => _handleSend(
                        localizations,
                        isLimitExceeded,
                        langCode,
                        modelService,
                        context.read<InputProvider>(),
                        conversationProvider,
                      ),
                      onApplyEditedMessage: () async =>
                          await widget.editService.applyEditedMessage(context),
                      onStop: () {
                        final voiceService = context.read<VoiceService>();
                        if (voiceService.isFlowActive) {
                          // [NEW] Flow Mode: Pause & Listen (Interruption)
                          voiceService.interruptFlowAndListen();
                          // Stop any text generation but keep session alive
                          context.read<ConversationProvider>().stopGenerating();
                        } else {
                          // Standard Mode: Stop Everything
                          context.read<StopService>().stopResponse();
                        }
                      },
                      // Logic Update: Null check before adding
                      onPhotoSelected: (photo) {
                        if (photo != null) {
                          context.read<InputProvider>().addAttachment(
                            photo,
                            isImage: true,
                          );
                        }
                      },
                      onCancelEditing: () {
                        widget.editService.cancelEditingMode();
                        widget.scrollService.updateButtonVisibility();
                      },
                    ));
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Logic Helpers ---

  Future<void> _handleSend(
    AppLocalizations localizations,
    bool isLimitExceeded,
    String langCode,
    ModelService modelService,
    InputProvider inputProvider,
    ConversationProvider conversationProvider,
  ) async {
    // Basic validation
    final isEnabled = _inputFieldKey.currentState?.isSendButtonEnabled ?? false;
    if (!isEnabled || conversationProvider.isWaitingForResponse) return;
    if (isLimitExceeded) return;

    // A. Apply Edit
    if (inputProvider.isEditingMode) {
      await widget.editService.applyEditedMessage(context);
      return;
    }

    // B. Send New Message
    final String messageText = _textController.text;

    // Define sessionProvider first
    final sessionProvider = context.read<ChatSessionProvider>();
    final isServerSide = Utils.isServerSideModel(
      sessionProvider.modelId,
      langCode: langCode,
      modelService: modelService,
    );

    final sendService = context.read<SendService>();
    final userProvider = context.read<UserProvider>();
    if (userProvider.isAnonymous) {
      final canSend = await sendService.checkGuestLimit(context, localizations);
      if (!mounted) return;
      if (!canSend) return;
    }

    // InputProvider clears attachments inside SendService, but we unfocus here
    FocusScope.of(context).unfocus();
    // Send Logic
    debugPrint(
      "ChatInputPanel: Sending message. Text length: ${messageText.length}. Attachments: ${inputProvider.attachments.length}",
    );
    final sendFuture = sendService.sendMessage(
      context: context,
      localizations: localizations,
      messageText: messageText,
      selectedPlugins: inputProvider.pluginDraft.snapshot(
        PluginClient.signedIn ?? '',
        messageText,
      ),
    );

    // UI Cleanup AFTER initiating send
    _textController.clear();
    inputProvider
        .clearAfterSend(); // Clears draft and attachments, persists toggles

    // Post-Send Review Triggers
    if (isServerSide) {
      sendFuture.then((success) {
        if (success && mounted) {
          unawaited(ReviewService().triggerReviewPromptIfNeeded(context));
        }
      });
    } else {
      _attachOfflineReviewListener(conversationProvider);
    }
  }

  void _attachOfflineReviewListener(ConversationProvider conversationProvider) {
    if (!conversationProvider.isWaitingForResponse) return;

    late VoidCallback listener;
    listener = () {
      if (!mounted) {
        conversationProvider.removeListener(listener);
        return;
      }
      if (!conversationProvider.isWaitingForResponse) {
        conversationProvider.removeListener(listener);
        unawaited(ReviewService().triggerReviewPromptIfNeeded(context));
      }
    };
    conversationProvider.addListener(listener);
  }
}

/// Keep one editor and focus node mounted through rapid chat switches.
class _ConversationFade extends StatefulWidget {
  const _ConversationFade({required this.id, required this.child});
  final String? id;
  final Widget child;

  @override
  State<_ConversationFade> createState() => _ConversationFadeState();
}

class _ConversationFadeState extends State<_ConversationFade> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(
    vsync: this, value: 1, duration: const Duration(milliseconds: 300),
  );

  @override
  void didUpdateWidget(_ConversationFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _opacity.forward(from: 0);
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity.drive(CurveTween(curve: Curves.easeOut)),
    child: widget.child,
  );
}
