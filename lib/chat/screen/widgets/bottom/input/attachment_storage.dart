import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;

/// Keeps picker images recognizable after their temporary filename is copied
/// into chat storage. The message model stores paths, so the chat renderer uses
/// the filename extension to distinguish images from other attachments.
class AttachmentStorage {
  static const _imageExtensionsByMimeType = <String, String>{
    'image/jpeg': '.jpg',
    'image/png': '.png',
    'image/webp': '.webp',
    'image/gif': '.gif',
    'image/bmp': '.bmp',
    'image/heic': '.heic',
    'image/heif': '.heif',
  };

  static String extensionFor({
    required String sourcePath,
    required bool isImage,
    String? mimeType,
    List<int>? headerBytes,
  }) {
    final existingExtension = p.extension(sourcePath).toLowerCase();
    if (existingExtension.isNotEmpty || !isImage) return existingExtension;

    final normalizedMimeType = mimeType?.split(';').first.trim().toLowerCase();
    final knownExtension = _imageExtensionsByMimeType[normalizedMimeType];
    if (knownExtension != null) return knownExtension;

    final detectedMimeType = lookupMimeType(
      sourcePath,
      headerBytes: headerBytes,
    );
    return _imageExtensionsByMimeType[detectedMimeType] ?? '.jpg';
  }
}
