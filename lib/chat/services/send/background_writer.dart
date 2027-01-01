import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';

import '../../messages/messages.dart';
import '../api.dart';
import '../background.dart';
import '../storage.dart';

/// Persists off-screen turns without depending on widgets or the active chat.
class BackgroundWriter {
  BackgroundWriter(this._backgroundTaskService);
  final BackgroundTaskService _backgroundTaskService;

  String _cleanFinalResponseText(String text) {
    return text.replaceAll(RegExp(r'\n---\s*$'), '').trimRight();
  }

  /// Persists the accumulated background buffer to the database as the AI message.
  Future<void> complete(
    String convId,
    int aiMessageIndex,
    String modelId,
  ) async {
    try {
      final accumulatedText = _backgroundTaskService.consumeBuffer(convId);
      final mediaAttachments = _backgroundTaskService.getMediaAttachments(
        convId,
      );

      if (accumulatedText.isEmpty && mediaAttachments.isEmpty) return;

      // Check if there's already a message in the DB (e.g. from background
      // media persistence) and merge with it.
      Message? existingMsg;
      try {
        existingMsg = await ChatStorageService.getMessageAtIndex(
          convId,
          aiMessageIndex,
        );
      } catch (_) {}

      final List<String> mergedAttachments = [];
      if (existingMsg != null) {
        mergedAttachments.addAll(existingMsg.attachmentPaths);
      }
      for (final path in mediaAttachments) {
        if (!mergedAttachments.contains(path)) {
          mergedAttachments.add(path);
        }
      }

      // Merge the durable tool-step trace: the steps recorded in background
      // task state (facts of this turn) union whatever the DB message
      // already carried. Steps recorded only in memory were lost when the
      // user left the chat mid-tool-flow — the DB write only happens at
      // finalization.
      final mergedToolSteps = <String>{
        if (existingMsg != null) ...existingMsg.toolSteps,
        ..._backgroundTaskService.getToolSteps(convId),
      }.toList(growable: false);

      // Build a finalized AI message from the accumulated text + media.
      final rawFinalText = existingMsg != null && accumulatedText.isEmpty
          ? existingMsg.text
          : accumulatedText;
      final String finalText = _cleanFinalResponseText(rawFinalText);

      final finalMessage = Message(
        id: existingMsg?.id,
        text: finalText,
        isUserMessage: false,
        isThinking: false,
        includeInContext: true,
        attachmentPaths: mergedAttachments,
        model: _backgroundTaskService.responseModel(convId) ?? existingMsg?.model ?? modelId,
        flowParticipant: existingMsg?.flowParticipant,
        webSearchSources: existingMsg?.webSearchSources,
        // Durable tool trace: steps recorded before the conversation went to
        // the background, merged with whatever the DB message already had.
        toolSteps: mergedToolSteps,
        isIncomplete: _backgroundTaskService.isTruncated(convId),
      );

      await ChatStorageService.upsertMessage(
        convId,
        aiMessageIndex,
        finalMessage,
      );
      debugPrint(
        '[SendService] Background completion persisted for $convId '
        '(${finalText.length} chars, ${mergedAttachments.length} media).',
      );
    } catch (e) {
      debugPrint('[SendService] Error persisting background completion');
    }
  }

  Future<void> fail(
    String convId,
    int aiMessageIndex,
    String? modelId,
    Object error,
    AppLocalizations localizations,
  ) async {
    try {
      final bufferedText = _backgroundTaskService.peekBuffer(convId);
      final mediaAttachments = _backgroundTaskService.getMediaAttachments(
        convId,
      );

      if (bufferedText.trim().isNotEmpty || mediaAttachments.isNotEmpty) {
        await complete(
          convId,
          aiMessageIndex,
          modelId ?? 'cortex/auto',
        );
        return;
      }

      Message? existingMsg;
      try {
        existingMsg = await ChatStorageService.getMessageAtIndex(
          convId,
          aiMessageIndex,
        );
      } catch (_) {}

      final errorText = error is ApiException
          ? error.message
          : localizations.anErrorOccurred;
      final mergedAttachments = <String>[
        if (existingMsg != null) ...existingMsg.attachmentPaths,
      ];
      for (final path in mediaAttachments) {
        if (!mergedAttachments.contains(path)) {
          mergedAttachments.add(path);
        }
      }

      final errorMessage = Message(
        id: existingMsg?.id,
        text: errorText,
        errorCode: error is ApiException ? error.code : null,
        isUserMessage: false,
        isThinking: false,
        isError: true,
        includeInContext: false,
        attachmentPaths: mergedAttachments,
        model: _backgroundTaskService.responseModel(convId) ?? existingMsg?.model ?? modelId,
        flowParticipant: existingMsg?.flowParticipant,
      );

      await ChatStorageService.upsertMessage(
        convId,
        aiMessageIndex,
        errorMessage,
      );
    } catch (persistError) {
      debugPrint(
        '[SendService] Error persisting background failure for $convId',
      );
    }
  }
}
