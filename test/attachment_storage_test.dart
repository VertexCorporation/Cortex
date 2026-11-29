import 'package:cortex/chat/screen/widgets/bottom/input/attachment_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttachmentStorage.extensionFor', () {
    test('uses the picker MIME type when an image path has no extension', () {
      expect(
        AttachmentStorage.extensionFor(
          sourcePath: '/cache/picker-file',
          isImage: true,
          mimeType: 'image/png',
        ),
        '.png',
      );
    });

    test('sniffs an extensionless image from its file header', () {
      expect(
        AttachmentStorage.extensionFor(
          sourcePath: '/cache/picker-file',
          isImage: true,
          headerBytes: const [
            0x89,
            0x50,
            0x4e,
            0x47,
            0x0d,
            0x0a,
            0x1a,
            0x0a,
            0x00,
            0x00,
            0x00,
            0x0d,
          ],
        ),
        '.png',
      );
    });

    test('preserves a known image extension and leaves documents alone', () {
      expect(
        AttachmentStorage.extensionFor(
          sourcePath: '/cache/photo.heif',
          isImage: true,
        ),
        '.heif',
      );
      expect(
        AttachmentStorage.extensionFor(
          sourcePath: '/cache/notes.pdf',
          isImage: false,
        ),
        '.pdf',
      );
      expect(
        AttachmentStorage.extensionFor(
          sourcePath: '/cache/unknown',
          isImage: false,
        ),
        '',
      );
    });
  });
}
