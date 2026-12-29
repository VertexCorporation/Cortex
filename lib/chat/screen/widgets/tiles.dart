import 'package:cortex/overflow.dart';
import '../../services/keyboard_scroll.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/design.dart';
// lib/chat/screen/selected/tiles.dart

import 'package:cortex/security/media_vault.dart';
import 'package:cortex/rag/extractors.dart';
import 'package:pdfrx/pdfrx.dart' show PdfViewer;
import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:path/path.dart' as p; // Standard path manipulation
import 'package:cortex/app.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/messages/viewer.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:cortex/arts/video_preview.dart';

import '../../../library/backend/data/service.dart';
import '../../../library/backend/data/entity.dart';
import '../../messages/tiles/ai.dart';
import '../../messages/tiles/user.dart';
import 'audio.dart';
import 'media.dart';

part 'tiles/video.dart';
part 'tiles/attachments.dart';

/// A utility class that acts as a factory for building different types of message widgets.
class Tiles {
  // --- USER MESSAGE TILES ---

  /// Builds a user's message tile, handling the switch between its normal and "editing" states.
  static Widget buildUserMessageTile({
    required BuildContext context,
    required Message message,
    required int index,
    Key? key,
    required bool isEditingMode,
    required int? editingMessageIndex,
    required VoidCallback onEdit,
    VoidCallback? onFadeOutComplete,
    required double screenWidth,
    required double screenHeight,
  }) {
    final isEditingThisMessage =
        isEditingMode && (editingMessageIndex == index);
    final bool isTablet = screenWidth >= CortexDesign.medium;

    // Dimensions
    final double padding = isTablet ? 20.0 : screenWidth * 0.04;
    final double fontSize = isTablet ? 16.0 : 15.0;
    final double borderRadius = isTablet ? 18.0 : 12.0;

    return AnimatedCrossFade(
      duration: CortexMotion.of(context, CortexMotion.crossFade),
      crossFadeState: isEditingThisMessage
          ? CrossFadeState.showFirst
          : CrossFadeState.showSecond,
      sizeCurve: Curves.easeInOut,
      alignment: Alignment.centerRight,
      // 1. Edit Indicator (When editing is active for this message)
      firstChild: Padding(
        key: ValueKey('editing_$index'),
        padding: EdgeInsets.all(padding),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.03,
            vertical: screenWidth * 0.02,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VertexIcon(
                Icons.info_rounded,
                color: AppColors.primaryColor.inverted,
                size: CortexDesign.icon,
              ),
              SizedBox(width: screenWidth * 0.02),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.editingMessageInfo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: fontSize,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      // 2. Normal Content
      secondChild: buildNormalUserContent(
        context: context,
        message: message,
        index: index,
        key: key,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        onEdit: onEdit,
        onFadeOutComplete: onFadeOutComplete,
      ),
    );
  }

  /// Builds the standard content for a user message (Attachments + Text Bubble).
  static Widget buildNormalUserContent({
    required BuildContext context,
    required Message message,
    required int index,
    Key? key,
    required double screenWidth,
    required double screenHeight,
    required VoidCallback onEdit,
    VoidCallback? onFadeOutComplete,
  }) {
    final bool isTablet = screenWidth >= CortexDesign.medium;
    final double rightPadding = isTablet
        ? screenWidth * 0.03
        : screenWidth * 0.04;

    return Column(
      key: ValueKey('normal_user_$index'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // --- ATTACHMENTS SECTION ---
        if (message.hasAttachments)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(
                right: rightPadding,
                bottom: screenHeight * 0.006,
              ),
              child: _buildAttachmentList(
                context: context,
                paths: message.attachmentPaths,
                isUser: true,
                screenWidth: screenWidth,
              ),
            ),
          ),

        // --- TEXT BUBBLE SECTION ---
        if (message.text.trim().isNotEmpty)
          UserMessageTile(
            message: message,
            key: key,
            onFadeOutComplete: onFadeOutComplete,
            onEdit: onEdit,
          ),
      ],
    );
  }

  // --- AI MESSAGE TILES ---

  /// Builds an AI's message tile (Attachments/Generated Images + Text Bubble).
  static Widget buildAIMessageTile({
    required BuildContext context,
    required Message message,
    required int index,
    required String modelId,
    required VoidCallback onReport,
    required void Function({String? newModelId}) onRegenerate,
    required VoidCallback onStop,
    required double screenWidth,
    required double screenHeight,
    required ModelService modelService,
    // "Continue generating" affordance for server-reported truncated
    // responses (`isIncomplete`). Rendered inside the truncation notice.
    VoidCallback? onContinue,
  }) {
    final langCode = Localizations.localeOf(context).languageCode;
    final preciseModelId = message.model ?? modelId;

    ModelEntity model;
    String correctImagePath;
    final convProvider = context.read<ConversationProvider>();

    if (modelService.hasModelInCache(preciseModelId)) {
      model = modelService.getPreciseModelData(
        preciseModelId,
        langCode: langCode,
      );
      correctImagePath = modelService.getModelImagePath(model);
    } else if (convProvider.persistedModelId == preciseModelId &&
        convProvider.persistedModelTitle != null) {
      // Restore from conversation snapshot if model is deleted
      model = ModelEntity.fromMap({
        'id': preciseModelId,
        'title': convProvider.persistedModelTitle,
        'imagePath': convProvider.persistedModelImagePath,
        'producer': 'Unknown',
        'type': 'online',
        'category': 'online',
      }, langCode);
      correctImagePath =
          convProvider.persistedModelImagePath ?? 'assets/icons/self.svg';
    } else {
      model = modelService.getPreciseModelData(
        preciseModelId,
        langCode: langCode,
      );
      correctImagePath = modelService.getModelImagePath(model);
    }

    final bool hasText = message.text.trim().isNotEmpty;
    final bool hasShimmer =
        message.pendingMediaType != MediaGenerationType.none;
    // UX rule:
    // - Text + media => media can stay above the text block.
    // - Media-only => render media below AI header (as part of the bubble flow).
    final bool shouldRenderMediaBelowHeader =
        !hasText && (message.hasAttachments || hasShimmer);
    // [FIX] Show placeholder even if isThinking is false, provided we have no text/attachments and no error
    // This handles the gap between "Thinking done" and "First token arrived"
    final bool showContent =
        hasText ||
        message.isThinking ||
        message.hasAttachments ||
        hasShimmer ||
        message.isError ||
        message.toolActivity.isNotEmpty ||
        message.toolSteps.isNotEmpty ||
        message.isIncomplete;

    // Media Widget - Shimmer placeholder OR real attachments with crossfade
    Widget mediaWidget;
    if (hasShimmer) {
      mediaWidget = MediaShimmerPlaceholder(
        key: ValueKey('shimmer_${message.pendingMediaType}'),
        type: message.pendingMediaType,
      );
    } else if (message.hasAttachments) {
      mediaWidget = _buildAttachmentList(
        key: const ValueKey('attachments'),
        context: context,
        paths: message.attachmentPaths,
        isUser: false,
        screenWidth: screenWidth,
      );
    } else {
      mediaWidget = const SizedBox.shrink(key: ValueKey('no_media'));
    }

    final embeddedMedia = (hasShimmer || message.hasAttachments)
        ? AnimatedSwitcher(
            duration: CortexMotion.of(context, CortexMotion.crossFade),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (Widget child, Animation<double> animation) {
              final slideAnimation =
                  Tween<Offset>(
                    begin: const Offset(0.08, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slideAnimation, child: child),
              );
            },
            layoutBuilder:
                (Widget? currentChild, List<Widget> previousChildren) {
                  return Stack(
                    alignment: Alignment.centerLeft,
                    children: <Widget>[...previousChildren, ?currentChild],
                  );
                },
            child: mediaWidget,
          )
        : null;

    // Text Content Widget (media is now embedded into the same tap/ripple container)
    final aiMessageContentWidget = AIMessageTile(
      message: message,
      avatarPath: correctImagePath,
      embeddedMedia: embeddedMedia,
      mediaAboveText: !shouldRenderMediaBelowHeader,
      onReport: onReport,
      onRegenerate: ({String? newModelId}) {
        debugPrint("[Tiles] Callback forwarding: '$newModelId'");
        onRegenerate(newModelId: newModelId);
      },
      onStop: onStop,
      parsedSpans: message.parsedSpans,
      onContinue: onContinue,
    );

    return Column(
      key: ValueKey('ai_message_${message.id ?? 'slot_$index'}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [if (showContent) aiMessageContentWidget],
    );
  }

  // --- TOP LEVEL BUILDERS (Unchanged Logic, just wiring) ---

  static Widget buildMessageTile({
    required BuildContext context,
    required Message message,
    required int index,
    Key? key,
    required bool isEditingMode,
    required int? editingMessageIndex,
    required VoidCallback onEdit,
    VoidCallback? onFadeOutComplete,
    required double screenWidth,
    required double screenHeight,
    required String modelId,
    required VoidCallback onReport,
    required void Function({String? newModelId}) onRegenerate,
    required VoidCallback onStop,
    required ModelService modelService,
    VoidCallback? onContinue,
  }) {
    if (message.isUserMessage) {
      return RepaintBoundary(
        key: key ?? ValueKey('message_slot_$index'),
        // PERFORMANCE: Repaint Boundary
        child: buildUserMessageTile(
          context: context,
          message: message,
          index: index,
          key: key,
          isEditingMode: isEditingMode,
          editingMessageIndex: editingMessageIndex,
          onEdit: onEdit,
          onFadeOutComplete: onFadeOutComplete,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
        ),
      );
    } else {
      return RepaintBoundary(
        key: key ?? ValueKey('message_slot_$index'),
        // PERFORMANCE: Repaint Boundary
        child: buildAIMessageTile(
          context: context,
          message: message,
          index: index,
          modelId: modelId,
          onReport: onReport,
          onRegenerate: onRegenerate,
          onStop: onStop,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
          modelService: modelService,
          onContinue: onContinue,
        ),
      );
    }
  }

  static Widget buildMessagesList({
    required BuildContext context,
    required List<Message> messages,
    required ScrollController scrollController,
    required bool isEditingMode,
    required int? editingMessageIndex,
    required String modelId,
    required VoidCallback onStop,
    required ValueChanged<int> onEdit,
    ValueChanged<int>? onFadeOutComplete,
    required void Function(int index, {String? newModelId}) onRegenerate,
    required ValueChanged<int> onReport,
    // "Continue generating" affordance for server-reported truncated
    // responses (`isIncomplete`), forwarded to every AI tile.
    void Function(int index)? onContinue,
    double bottomPadding = 0.0,
  }) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final modelService = context.read<ModelService>();
    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double totalTopPadding = statusBarHeight;

    // Pre-compute separator to avoid closure allocation per frame
    final separatorWidget = SizedBox(height: screenHeight * 0.01);

    // Filter invisible messages but keep track of original indices
    final List<int> visibleIndices = [];
    for (int i = 0; i < messages.length; i++) {
      if (messages[i].isVisible) {
        visibleIndices.add(i);
      }
    }

    final messageMaxWidth = screenWidth.clamp(0.0, CortexDesign.readingWidth);

    return Center(
      child: Container(
        constraints: BoxConstraints(maxWidth: messageMaxWidth),
        child: ListView.separated(
          controller: scrollController,
          physics: ChatKeyboardPhysics(View.of(context), parent: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics())),
          padding: EdgeInsets.only(
            top: totalTopPadding,
            bottom: bottomPadding + (screenHeight * 0.01),
          ),
          // ignore: deprecated_member_use
          cacheExtent: 2500, // PERFORMANCE: Keep generous cache extent for smooth scrolling
          addAutomaticKeepAlives: true, // FIX: Restored to true to prevent scroll jumps on viewport resize for variable-height messages
          addRepaintBoundaries:
              true, // PERFORMANCE: Independent Repaint boundaries per tile
          itemCount: visibleIndices.length,
          separatorBuilder: (context, index) => separatorWidget,
          itemBuilder: (context, index) {
            final int realIndex = visibleIndices[index];
            Message message = messages[realIndex];

            final bool isMessageUnderEdit =
                isEditingMode &&
                editingMessageIndex != null &&
                realIndex > editingMessageIndex;
            if (isMessageUnderEdit) {
              message = message.copyWith(opacity: 0.0);
            }

            return buildMessageTile(
              context: context,
              message: message,
              index: realIndex,
              key: ValueKey(message.id ?? 'message_slot_$realIndex'),
              isEditingMode: isEditingMode,
              editingMessageIndex: editingMessageIndex,
              onEdit: () => onEdit(realIndex),
              onFadeOutComplete: isMessageUnderEdit
                  ? null
                  : () => onFadeOutComplete?.call(realIndex),
              screenWidth: messageMaxWidth,
              screenHeight: screenHeight,
              modelId: modelId,
              onReport: () => onReport(realIndex),
              onRegenerate: ({String? newModelId}) {
                onRegenerate(realIndex, newModelId: newModelId);
              },
              onStop: onStop,
              modelService: modelService,
              onContinue: onContinue == null
                  ? null
                  : () => onContinue.call(realIndex),
            );
          },
        ),
      ),
    );
  }
}
