part of '../offline_pdf.dart';

List<String> _normalizeLines(String text) {
  return text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map(
        (line) => line
            .replaceAll('\t', '    ')
            .replaceAll(RegExp(r' {6,}'), '    ')
            .trim(),
      )
      .where((line) => line.isNotEmpty)
      .toList(growable: false);
}

int _lastBoundary(String text) {
  final newline = text.lastIndexOf('\n');
  if (newline >= text.length ~/ 2) return newline + 1;

  int lastSentenceEnd = -1;
  for (final match in RegExp(r'[.!?]\s').allMatches(text)) {
    lastSentenceEnd = match.end;
  }
  return lastSentenceEnd > text.length ~/ 2
      ? lastSentenceEnd
      : text.length;
}

bool _looksLikeHeading(String line) {
  final value = line.trim();
  if (value.length < 3 || value.length > 120) return false;

  if (RegExp(r'^\d+(?:\.\d+){0,4}[.)]?\s+\S+').hasMatch(value)) {
    return true;
  }
  if (RegExp(
    r'^(chapter|section|part|bölüm|kısım)\s+\S+',
    caseSensitive: false,
  ).hasMatch(value)) {
    return true;
  }

  final letters = value.runes
      .map(String.fromCharCode)
      .where(
        (char) => RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(char),
      )
      .toList(growable: false);
  if (letters.length < 3) return false;
  final uppercase = letters.where((char) => char == char.toUpperCase()).length;
  return uppercase / letters.length >= 0.82 && value.split(' ').length <= 14;
}

bool _looksTableLike(String line) {
  if (line.contains('|')) return true;
  if (RegExp(r'\S\s{2,}\S').hasMatch(line)) return true;
  final digits = RegExp(r'\d').allMatches(line).length;
  final separators = RegExp(r'[:;,%₺$€£]').allMatches(line).length;
  return digits >= 3 && separators >= 1;
}

String _normalizeBoundaryLine(String line) {
  return line
      .toLowerCase()
      .replaceAll(RegExp(r'\d+'), '#')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _normalizeForMatch(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _safeLabel(String value) {
  return value
      .replaceAll(RegExp(r'[\[\]\r\n]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _safeEvidence(String value) {
  return value
      .replaceAll('[DOCUMENT_CONTEXT]', 'DOCUMENT_CONTEXT')
      .replaceAll('[/DOCUMENT_CONTEXT]', '/DOCUMENT_CONTEXT')
      .replaceAll(RegExp(r'\[SOURCE\s', caseSensitive: false), '[SOURCE_TEXT ');
}

String _nearDuplicateFingerprint(String text) {
  final normalized = _normalizeForMatch(text);
  final sample = normalized.length <= 180
      ? normalized
      : '${normalized.substring(0, 90)}|'
          '${normalized.substring(normalized.length - 90)}';
  return sha1.convert(utf8.encode(sample)).toString();
}

String _fingerprint({
  required String path,
  required int size,
  required int modifiedMillis,
}) {
  final value = '${OfflinePdfContextService._cacheVersion}|$path|$size|$modifiedMillis';
  return sha256.convert(utf8.encode(value)).toString();
}

extension _OfflinePdfContextServiceChunking on OfflinePdfContextService {
  Set<String> _detectRepeatedBoundaryLines(List<_RawPage> pages) {
    if (pages.length < 4) return const <String>{};
    final counts = <String, int>{};

    for (final page in pages) {
      final candidates = <String>{};
      candidates.addAll(page.lines.take(2));
      if (page.lines.length > 2) {
        candidates.addAll(page.lines.skip(page.lines.length - 2));
      }
      for (final line in candidates) {
        final normalized = _normalizeBoundaryLine(line);
        if (normalized.length < 3 || normalized.length > 140) continue;
        counts[normalized] = (counts[normalized] ?? 0) + 1;
      }
    }

    var threshold = (pages.length * 0.35).ceil();
    if (threshold < 3) threshold = 3;
    if (threshold > pages.length) threshold = pages.length;

    return counts.entries
        .where((entry) => entry.value >= threshold)
        .map((entry) => entry.key)
        .toSet();
  }

  List<String> _cleanPage(List<String> lines, Set<String> boilerplate) {
    final cleaned = <String>[];
    for (final line in lines) {
      // Bare page numbers are metadata, not evidence.
      if (RegExp(r'^[-–—]?\s*\d{1,5}\s*[-–—]?$').hasMatch(line)) continue;
      if (boilerplate.contains(_normalizeBoundaryLine(line))) continue;
      cleaned.add(line);
    }
    return cleaned;
  }

  List<_ChunkDraft> _chunkPage(List<String> lines) {
    if (lines.isEmpty) return const <_ChunkDraft>[];

    final blocks = <_Block>[];
    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      if (_looksLikeHeading(line)) {
        blocks.add(_Block(text: line, heading: line, tableLike: false));
        i++;
        continue;
      }

      final tableLike = _looksTableLike(line);
      final buffer = StringBuffer(line);
      i++;
      while (i < lines.length &&
          !_looksLikeHeading(lines[i]) &&
          _looksTableLike(lines[i]) == tableLike &&
          buffer.length + lines[i].length + 1 <= OfflinePdfContextService._canonicalChunkChars) {
        buffer.write('\n');
        buffer.write(lines[i]);
        i++;
      }
      blocks.add(
        _Block(
          text: buffer.toString(),
          heading: '',
          tableLike: tableLike,
        ),
      );
    }

    final chunks = <_ChunkDraft>[];
    var activeHeading = '';
    var current = StringBuffer();
    var currentTableLike = false;

    void flush() {
      final text = current.toString().trim();
      if (text.isNotEmpty) {
        chunks.add(
          _ChunkDraft(
            text: text,
            heading: activeHeading,
            tableLike: currentTableLike,
          ),
        );
      }
      current = StringBuffer();
      currentTableLike = false;
    }

    for (final block in blocks) {
      if (block.heading.isNotEmpty) {
        if (current.length > 0) flush();
        activeHeading = block.heading;
        continue;
      }

      if (block.text.length > OfflinePdfContextService._canonicalChunkChars) {
        if (current.length > 0) flush();
        var offset = 0;
        while (offset < block.text.length) {
          var end = offset + OfflinePdfContextService._canonicalChunkChars;
          if (end > block.text.length) end = block.text.length;
          if (end < block.text.length) {
            final boundary = _lastBoundary(block.text.substring(offset, end));
            if (boundary > OfflinePdfContextService._canonicalChunkChars ~/ 2) {
              end = offset + boundary;
            }
          }

          final text = block.text.substring(offset, end).trim();
          if (text.isNotEmpty) {
            chunks.add(
              _ChunkDraft(
                text: text,
                heading: activeHeading,
                tableLike: block.tableLike,
              ),
            );
          }

          if (end >= block.text.length) break;
          var nextOffset = end - OfflinePdfContextService._longBlockOverlapChars;
          if (nextOffset <= offset) nextOffset = end;
          offset = nextOffset;
        }
        continue;
      }

      if (current.length > 0 &&
          current.length + block.text.length + 2 > OfflinePdfContextService._canonicalChunkChars) {
        flush();
      }
      if (current.length > 0) current.write('\n\n');
      current.write(block.text);
      currentTableLike = currentTableLike || block.tableLike;
    }
    if (current.length > 0) flush();
    return chunks;
  }

  Future<Directory> _cacheDirectory() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(p.join(root.path, 'offline_pdf_index'));
    await directory.create(recursive: true);
    return directory;
  }
}
