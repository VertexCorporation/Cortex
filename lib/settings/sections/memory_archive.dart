import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZipDirectory, InputStream, getCrc32;

/// Only decode a single explicit memory file. Never unpack chat history,
/// uploaded files or arbitrary paths from an account export.
Future<String> readMemoryZip(Uint8List bytes) async {
  const limit = 1000000;
  if (bytes.length > 32000000) throw const FormatException();
  final directory = ZipDirectory.read(InputStream(bytes));
  final header = directory.fileHeaders
      .where(
        (h) => RegExp(
          r'(^|/)(saved[_-]?)?memories\.(json|txt|md)$',
          caseSensitive: false,
        ).hasMatch(h.filename),
      )
      .single;
  if ((header.generalPurposeBitFlag & 1) != 0 ||
      ![0, 8].contains(header.compressionMethod) ||
      (header.uncompressedSize ?? limit + 1) > limit) {
    throw const FormatException();
  }
  final offset = header.localHeaderOffset!;
  final data = ByteData.sublistView(bytes);
  final start =
      offset +
      30 +
      data.getUint16(offset + 26, Endian.little) +
      data.getUint16(offset + 28, Endian.little);
  final raw = Uint8List.sublistView(
    bytes,
    start,
    start + header.compressedSize!,
  );
  final result = BytesBuilder(copy: false);
  final stream = Stream<List<int>>.value(raw);
  await for (final part
      in header.compressionMethod == 8
          ? stream.transform(ZLibDecoder(raw: true))
          : stream) {
    if (result.length + part.length > limit) throw const FormatException();
    result.add(part);
  }
  final content = result.takeBytes();
  if (content.length != header.uncompressedSize ||
      getCrc32(content) != header.crc32) {
    throw const FormatException();
  }
  return utf8.decode(content);
}
