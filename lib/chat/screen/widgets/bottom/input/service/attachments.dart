part of '../service.dart';

extension _InputServiceAttachments on InputService {
  /// Validates file size and adds it to the provider if safe.
  /// Web implementation: reads the picked file's bytes (dart:io operations
  /// are unavailable in the browser) and stores the attachment as a `data:`
  /// URL path so the send pipeline (Utils.processAttachment) can render it
  /// as a media block without touching dart:io.
  Future<void> _validateAndAddWebAttachment(
      InputProvider inputProvider, XFile pickedFile,
      {required bool isImage}) async {
    try {
      final bytes = await pickedFile.readAsBytes();
      if (bytes.lengthInBytes > InputService._maxFileSizeInBytes) {
        debugPrint(
            "Web attachment rejected: Size (${bytes.lengthInBytes / 1024 / 1024} MB) exceeds limit.");
        return;
      }

      final mimeType = lookupMimeType(pickedFile.name, headerBytes: bytes) ??
          (isImage ? 'image/jpeg' : 'application/octet-stream');
      final dataUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';
      final type = isImage || mimeType.startsWith('image/')
          ? AttachmentType.image
          : AttachmentType.document;

      debugPrint(
          "InputService: Web attachment validated (${bytes.lengthInBytes} bytes). Adding to provider.");
      inputProvider.addAttachment(File(dataUrl), isImage: type == AttachmentType.image);
    } catch (e) {
      debugPrint("Error validating web attachment: $e");
    }
  }

  /// Validates file size and adds it to the provider if safe.
  Future<void> _validateAndAddAttachment(InputProvider inputProvider, File file,
      {required bool isImage, String? identifier, String? originalName}) async {
    try {
      final int sizeInBytes = await file.length();

      if (sizeInBytes > InputService._maxFileSizeInBytes) {
        debugPrint(
            "File rejected: Size (${sizeInBytes / 1024 / 1024} MB) exceeds limit.");
        return;
      }

      // Pickers hand out files in the OS-purgeable cache directory; the
      // attachment and the chat history that references it have to survive
      // app restarts, so the file is copied into app Documents before it
      // becomes an attachment.
      final durableFile = await _copyToDurableStorage(file, originalName: originalName);
      await SpaceSource.remember(MediaVault.persistent(durableFile.path), identifier);

      // Add to provider
      debugPrint(
          "InputService: File validated.");
      inputProvider.addAttachment(durableFile, isImage: isImage);
    } catch (e) {
      debugPrint("Error validating file.");
    }
  }

  /// Copies a freshly picked file from the volatile picker cache into
  /// `<appDocuments>/attachments/` so the path stored in the message stays
  /// valid across restarts. Falls back to the original path when the copy
  /// fails, so a valid pick is never lost to disk trouble.
  Future<File> _copyToDurableStorage(File source, {String? originalName}) async {
    try {
      final owner = MediaVault.owner;
      final dir = await getApplicationDocumentsDirectory();
      final attachmentsDir = Directory('${dir.path}/attachments');
      if (!await attachmentsDir.exists()) {
        await attachmentsDir.create(recursive: true);
      }
      final int lastSlash = source.path.lastIndexOf('/');
      final int lastDot = source.path.lastIndexOf('.');
      final String ext = (lastDot > lastSlash && lastDot >= 0)
          ? source.path.substring(lastDot)
          : '';
      final target = File('${attachmentsDir.path}/${const Uuid().v4()}$ext');
      await MediaVault.store(source, target, owner);
      if (originalName != null) {
        await MediaVault.rememberLabel(target.path, originalName, owner);
      }
      return await MediaVault.open(target, expected: owner);
    } catch (e) {
      if (MediaVault.enabled) rethrow;
      debugPrint("InputService: Durable copy failed.");
      return source;
    }
  }

  /// If a server-side series contains a dedicated vision variant, select that
  /// concrete variant as soon as an image is attached. This keeps the visible
  /// series choice while preventing SendService from ever silently falling
  /// back to the first text-only variant for the image request.
  void _promoteSelectedSeriesForImage(BuildContext context) {
    final sessionProvider = context.read<ChatSessionProvider>();
    if (sessionProvider.isDynamicChat) return;

    final selected = sessionProvider.selectedModel;
    final variants = selected?.variants;
    if (selected == null ||
        !selected.isServerSide ||
        variants == null ||
        variants.isEmpty) {
      return;
    }

    String? fallbackVisionId;
    String? preferredVisionId;

    for (final entry in variants.entries) {
      final raw = entry.value;
      if (raw is! Map) continue;
      final variant = Map<String, dynamic>.from(raw);
      final modalities = variant['modalities'];
      if (modalities is! Map || modalities['image'] != true) continue;

      final id = variant['id']?.toString().trim() ?? entry.key.trim();
      if (id.isEmpty || id.toLowerCase().contains('guard')) continue;

      fallbackVisionId ??= id;
      final tier = variant['tier']?.toString().toLowerCase() ?? 'free';
      final needsPaidAccess = tier == 'premium' ||
          tier == 'plus' ||
          tier == 'pro' ||
          tier == 'ultra';
      if (!needsPaidAccess || sessionProvider.isUserSubscribed) {
        preferredVisionId = id;
        break;
      }
    }

    final targetId = preferredVisionId ??
        (sessionProvider.isUserSubscribed ? fallbackVisionId : null);
    if (targetId == null || targetId == sessionProvider.modelId) return;

    debugPrint(
        "[InputService] Image attached. Promoting series '${selected.id}' to vision variant '$targetId'.");
    sessionProvider.updateActiveModelVariant(targetId);
  }
}
