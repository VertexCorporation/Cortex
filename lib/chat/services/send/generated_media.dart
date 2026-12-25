part of '../send.dart';

enum _GeneratedMedia {
  image('Image', ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp', 'heic']),
  audio('Audio', ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac']),
  video('Video', ['mp4', 'webm', 'mov', 'mkv', 'm4v']);

  const _GeneratedMedia(this.label, this.extensions);
  final String label;
  final List<String> extensions;
}

extension _SendMedia on SendService {
  bool _isCurrentAiMessageForModel(
    String convId,
    int aiMessageIndex,
    String modelId,
  ) {
    if (!_isConversationActive(convId)) return true;

    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return false;

    final messageModelId = messages[aiMessageIndex].model;
    return messageModelId == null || messageModelId == modelId;
  }

  void _clearPendingMediaState(String convId, int aiMessageIndex) {
    _backgroundTaskService.setPendingMediaType(
      convId,
      MediaGenerationType.none,
    );

    if (!_isConversationActive(convId)) return;

    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

    final message = messages[aiMessageIndex];
    if (message.pendingMediaType == MediaGenerationType.none) return;

    _conversationProvider.updateMessageAtIndex(
      aiMessageIndex,
      message.copyWith(pendingMediaType: MediaGenerationType.none),
    );
  }

  Future<void> _receiveMedia(
    _GeneratedMedia kind,
    String url,
    String targetConvId,
    int aiMessageIndex,
    String modelId,
  ) async {
    if (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive) {
      debugPrint('[SendService] ${kind.label} blocked: voice/flow mode active.');
      return;
    }
    if (_conversationProvider.wasResponseStopped &&
        _isConversationActive(targetConvId)) {
      return;
    }
    if (!_isCurrentAiMessageForModel(targetConvId, aiMessageIndex, modelId)) {
      return;
    }
    try {
      final finalPath = isFluxId(targetConvId) ? url : await _persistGeneratedMedia(
        url: url,
        dataPrefix: 'data:${kind.name}',
        allowedExtensions: kind.extensions,
        fallbackExtension: kind.extensions.first,
      );
      await _attachGeneratedMediaToAiMessage(
        aiMessageIndex: aiMessageIndex,
        mediaPath: finalPath,
        targetConvId: targetConvId,
      );
    } catch (_) {
      debugPrint('${kind.label} parse/save error');
    }
  }

  void _markMediaGenerating(
    String type, String targetConvId, int aiMessageIndex, String modelId,
  ) {
    // Block media generation indicator in voice/flow mode
    if (_inputProvider.isVoiceModeActive || _voiceService.isFlowActive) {
      return;
    }
    if (_conversationProvider.wasResponseStopped &&
        _isConversationActive(targetConvId)) {
      return;
    }
    final mediaType = switch (type) {
      'audio' => MediaGenerationType.audio,
      'image' => MediaGenerationType.image,
      'video' => MediaGenerationType.video,
      'document' => MediaGenerationType.document,
      _ => MediaGenerationType.none,
    };
    if (mediaType == MediaGenerationType.none) return;
    if (!_isCurrentAiMessageForModel(
      targetConvId,
      aiMessageIndex,
      modelId,
    )) {
      return;
    }

    // Track this in the background state regardless of the current screen,
    // so re-entering the chat can restore the shimmer immediately.
    _backgroundTaskService.setPendingMediaType(targetConvId, mediaType);

    if (_isConversationActive(targetConvId)) {
      final messages = _conversationProvider.messages;
      if (aiMessageIndex >= 0 && aiMessageIndex < messages.length) {
        final msg = messages[aiMessageIndex];
        _conversationProvider.updateMessageAtIndex(
          aiMessageIndex,
          msg.copyWith(pendingMediaType: mediaType),
        );
        if (_scrollService.isUserAtBottom()) {
          _scrollService.scrollToBottom(
            duration: const Duration(milliseconds: 100),
          );
        }
      }
    }
  }

  Future<void> _attachGeneratedMediaToAiMessage({
    required int aiMessageIndex,
    required String mediaPath,
    required String targetConvId,
  }) async {
    // GENERATED MEDIA PERSISTENCE LOG (item: media disappearing after app
    // restart). A local path under the app's Documents directory is durable;
    // a remote URL is NOT — MediaSaver falls back to it only when the file
    // download failed, and the URL is typically a short-lived signed CDN
    // link. Arts intentionally skips http(s) paths, so a URL fallback means
    // the item will not survive restart. This log makes the degradation
    // visible in production logs.
    if (mediaPath.startsWith('http://') || mediaPath.startsWith('https://')) {
      debugPrint(
        '[SendService] MEDIA PERSISTENCE WARNING: generated media '
        'stored as a remote URL (local download failed) — it will render '
        'this session but will NOT survive as a local file. conv='
        '$targetConvId index=$aiMessageIndex',
      );
    } else {
      debugPrint(
        '[SendService] Generated media attached (conv='
        '$targetConvId, index=$aiMessageIndex, '
        'file=${mediaPath.split('/').last})',
      );
    }
    _backgroundTaskService.addMediaAttachment(targetConvId, mediaPath);
    _backgroundTaskService.setPendingMediaType(
      targetConvId,
      MediaGenerationType.none,
    );

    if (_isConversationActive(targetConvId)) {
      // FOREGROUND: Attach to the live UI message.
      final messages = _conversationProvider.messages;
      if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return;

      final Message currentAiMessage = messages[aiMessageIndex];
      final updatedAttachments = List<String>.from(
        currentAiMessage.attachmentPaths,
      );
      if (!updatedAttachments.contains(mediaPath)) {
        updatedAttachments.add(mediaPath);
      }

      final updatedMessage = currentAiMessage.copyWith(
        attachmentPaths: updatedAttachments,
        pendingMediaType: MediaGenerationType.none,
      );

      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        updatedMessage,
      );
      if (_conversationProvider.conversationID != null) {
        await ChatStorageService.upsertMessage(
          _conversationProvider.conversationID!,
          aiMessageIndex,
          updatedMessage,
        );
      }
      if (_scrollService.isUserAtBottom()) {
        _scrollService.scrollToBottom(
          duration: const Duration(milliseconds: 100),
        );
      }
    } else {
      // BACKGROUND: User has left this chat. Persist media directly to DB
      // and track in background task service so it can be merged on re-entry.
      // Persist directly to the database.
      try {
        final existingMsg = await ChatStorageService.getMessageAtIndex(
          targetConvId,
          aiMessageIndex,
        );
        if (existingMsg != null) {
          final updatedAttachments = List<String>.from(
            existingMsg.attachmentPaths,
          );
          if (!updatedAttachments.contains(mediaPath)) {
            updatedAttachments.add(mediaPath);
          }
          final updatedMessage = existingMsg.copyWith(
            attachmentPaths: updatedAttachments,
            pendingMediaType: MediaGenerationType.none,
          );
          await ChatStorageService.upsertMessage(
            targetConvId,
            aiMessageIndex,
            updatedMessage,
          );
        } else {
          // No existing message yet — create a minimal one with the media.
          final mediaMessage = Message(
            text: '',
            isUserMessage: false,
            attachmentPaths: [mediaPath],
            isThinking: false,
            includeInContext: true,
          );
          await ChatStorageService.upsertMessage(
            targetConvId,
            aiMessageIndex,
            mediaMessage,
          );
        }
        debugPrint(
          '[SendService] Background media persisted for $targetConvId: $mediaPath',
        );
      } catch (e) {
        debugPrint('[SendService] Error persisting background media');
      }
    }
  }

  Future<String> _persistGeneratedMedia({
    required String url,
    required String dataPrefix,
    required List<String> allowedExtensions,
    required String fallbackExtension,
  }) => MediaSaver.persistGeneratedMedia(
    url: url,
    dataPrefix: dataPrefix,
    allowedExtensions: allowedExtensions,
    fallbackExtension: fallbackExtension,
  );

  /// Replace a text model's image tag before re-entering the send pipeline.
  ({String prompt, String modelId})? _prepareImageRedirect(
    String convId,
    int aiMessageIndex,
    String text,
    AppLocalizations localizations,
  ) {
    if (!_isConversationActive(convId)) return null;
    final messages = _conversationProvider.messages;
    if (aiMessageIndex < 0 || aiMessageIndex >= messages.length) return null;
    final botText = messages[aiMessageIndex].text.trim();
    if (!_imageTag.hasMatch(botText)) return null;

    debugPrint(
      "[SendService] <image> tag intercepted. Re-routing to image model...",
    );
    final embedded = _imagePrompt.firstMatch(botText)?.group(1)?.trim();
    final prompt = embedded != null && embedded.isNotEmpty ? embedded : text;
    _conversationProvider.updateMessageAtIndex(
      aiMessageIndex,
      messages[aiMessageIndex].copyWith(text: ""),
    );

    final candidates = _modelService.getCachedModelsSync().where(
      (m) => m.category == 'image' &&
          m.outputs['image'] == true &&
          m.type == 'online',
    ).toList();
    if (candidates.isEmpty) {
      debugPrint(
        "[SendService] No image generation models available. Showing fallback text.",
      );
      _conversationProvider.updateMessageAtIndex(
        aiMessageIndex,
        messages[aiMessageIndex].copyWith(
          text: localizations.errorNoModelsAvailable,
        ),
      );
      return null;
    }

    final model = candidates.firstWhere(
      (m) => !m.isPremium,
      orElse: () => candidates.first,
    );
    debugPrint("[SendService] Re-routing to image model: ${model.id}");
    return (prompt: prompt, modelId: model.id);
  }

  static final _imageTag = RegExp(
    r'^\s*<image\s*/?\s*>.*$|^\s*<image>(.*?)</image>\s*$',
    caseSensitive: false,
    dotAll: true,
  );
  static final _imagePrompt = RegExp(
    r'<image>(.*?)</image>',
    caseSensitive: false,
    dotAll: true,
  );
}
