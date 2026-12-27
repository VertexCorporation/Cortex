// lib/chat/screen/widgets/list.dart
import 'package:cortex/theme.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/edit.dart';
import 'package:cortex/chat/services/regenerate.dart';
import 'package:cortex/chat/services/stop.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/chat/screen/widgets/tiles.dart';
import 'package:cortex/chat/messages/options/report.dart';
import 'package:cortex/chat/messages/tiles/ai.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/chat/services/scroll.dart';

class ChatMessageList extends StatefulWidget {
  final ScrollController scrollController;
  final EditService editService;
  final double bottomPadding;

  const ChatMessageList({
    super.key,
    required this.scrollController,
    required this.editService,
    this.bottomPadding = 0.0,
  });

  @override
  State<ChatMessageList> createState() => _ChatMessageListState();
}

class _ChatMessageListState extends State<ChatMessageList> {
  String? _lastConversationId;
  bool _conversationObserved = false;
  @override
  void initState() {
    super.initState();
    // Scroll to bottom on initial load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottomIfNeeded();
    });
  }

  void _scrollToBottomIfNeeded() {
    if (!mounted) return;
    context.read<ScrollService>().jumpToBottom();
  }

  void _keepRevealedTextVisible() {
    if (!mounted) return;
    context.read<ScrollService>().maintainScrollAtBottom(threshold: 120);
  }

  @override
  void didUpdateWidget(covariant ChatMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If we want to detect "new chat" specifically, we might need to watch the conversation ID.
    // For now, let's rely on the parent rebuild or key change if checking a new chat.
    // Usually, changing chats rebuilds this widget entirely if key changes.
  }

  @override
  Widget build(BuildContext context) {
    final conversationProvider = context.watch<ConversationProvider>();
    final sessionProvider = context.watch<ChatSessionProvider>();
    final inputProvider = context.watch<InputProvider>();
    context.watch<ThemeProvider>();

    if (!_conversationObserved ||
        _lastConversationId != conversationProvider.conversationID) {
      _conversationObserved = true;
      _lastConversationId = conversationProvider.conversationID;
      context.read<ScrollService>().beginConversation();
    }
    final messages = conversationProvider.messages;

    // Scroll to bottom when messages just finished loading (switching chats)
    if (conversationProvider.justFinishedLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottomIfNeeded();
        // Consume the flag so we don't scroll again on every rebuild
        conversationProvider.consumeJustFinishedLoadingFlag();
      });
    }

    // Use a unique key based on conversation ID to force a fresh state (and thus initState scroll) when chat changes
    // This is the cleanest way to ensure "open new chat -> scroll to bottom".
    // We assume conversationProvider.conversationID changes.

    return TweenAnimationBuilder<double>(
      key: ValueKey(conversationProvider.conversationID),
      tween: Tween(begin: conversationProvider.justFinishedLoading && conversationProvider.fadeLoadedMessages ? 0.0 : 1.0, end: 1.0),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:200),
      curve: Curves.easeOut,
      builder: (_, t, child) => Opacity(opacity:t,child:child),
      child: NotificationListener<Notification>(
      onNotification: (notification) {
        if (notification is ScrollNotification) {
          context.read<ScrollService>().handleScrollNotification(notification);
        }
        if (notification is AiStreamFinishedNotification) {
          context.read<ScrollService>().scrollToBottom(threshold: 2);
        }
        if (notification is AiMessageRevealNotification) {
          _keepRevealedTextVisible();
          return false;
        }
        // Trigger scroll visibility update when scroll metrics (like maxScrollExtent) change
        if (notification is ScrollMetricsNotification) {
          final scroll = context.read<ScrollService>();
          scroll.updateButtonVisibility();
          if (notification.depth == 0 && !conversationProvider.justFinishedLoading &&
              messages.isNotEmpty && !messages.last.isUserMessage &&
              !messages.last.fromHistory) {
            scroll.scrollToBottom(threshold: 2);
          }
        }
        return false; // let the notification bubble up
      },
      child: ScrollFog(
        scrollController: widget.scrollController,
        showBottom: true,
        showTop: true,
        topFogHeight: MediaQuery.of(context).size.height * 0.05,
        bottomFogHeight: MediaQuery.of(context).size.height * 0.05,
        child: Tiles.buildMessagesList(
          context: context,
          messages: messages,
          scrollController: widget.scrollController,
          modelId: sessionProvider.modelId ?? '',
          isEditingMode: inputProvider.isEditingMode,
          editingMessageIndex: inputProvider.editingMessageIndex,
          bottomPadding: widget.bottomPadding,
          onStop: context.read<StopService>().stopResponse,
          onEdit: (index) => widget.editService.startEditingMessage(index),
          onFadeOutComplete: (index) {
            final current = conversationProvider.messages;
            if (index < current.length && current[index].opacity == 0) {
              conversationProvider.removeMessageAtIndex(index);
            }
          },
          onRegenerate: (int index, {String? newModelId}) {
            _handleRegenerate(
                context, index, newModelId, sessionProvider.isDynamicChat);
          },
          onReport: (index) {
            _handleReport(context, index, conversationProvider);
          },
          onContinue: (int index) {
            context.read<RegenerateService>().onContinue(
                  index,
                  context: context,
                );
          },
        ),
      ),
    ));
  }

  void _handleRegenerate(
      BuildContext context, int index, String? newModelId, bool isDynamic) {
    context.read<RegenerateService>().onRegenerate(
          index,
          context: context,
          newModelId: newModelId,
          isDynamicRegenerate: isDynamic,
        );
  }

  void _handleReport(BuildContext context, int index,
      ConversationProvider conversationProvider) {
    if (!_conversationObserved ||
        _lastConversationId != conversationProvider.conversationID) {
      _conversationObserved = true;
      _lastConversationId = conversationProvider.conversationID;
      context.read<ScrollService>().beginConversation();
    }
    final messages = conversationProvider.messages;
    if (index < 0 || index >= messages.length) return;

    final message = messages[index];
    final modelId = message.model;

    if (modelId == null) return;

    ReportDialog.show(
      context,
      aiMessage: message.text,
      modelId: modelId,
      onReportSuccess: () {
        final updatedMessage = message.copyWith(isReported: true);
        conversationProvider.updateMessageAtIndex(index, updatedMessage);

        if (conversationProvider.conversationID != null) {
          ChatStorageService.updateStoredMessage(
            conversationProvider.conversationID!,
            updatedMessage,
            index,
          );
        }
      },
    );
  }
}
