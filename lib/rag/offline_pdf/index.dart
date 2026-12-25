part of '../offline_pdf.dart';

class _PdfIndex {
  final int version;
  final String path;
  final String fileName;
  final int sizeBytes;
  final int modifiedMillis;
  final int totalPageCount;
  final int parsedPageCount;
  final String? notice;
  final List<_PdfChunk> chunks;

  const _PdfIndex({
    required this.version,
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedMillis,
    required this.totalPageCount,
    required this.parsedPageCount,
    required this.notice,
    required this.chunks,
  });

  _PdfChunk? chunkByOrdinal(int ordinal) {
    if (ordinal < 0 || ordinal >= chunks.length) return null;
    final candidate = chunks[ordinal];
    if (candidate.ordinal == ordinal) return candidate;
    return chunks.where((chunk) => chunk.ordinal == ordinal).firstOrNull;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': version,
        'path': path,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        'modifiedMillis': modifiedMillis,
        'totalPageCount': totalPageCount,
        'parsedPageCount': parsedPageCount,
        'notice': notice,
        'chunks': chunks.map((chunk) => chunk.toJson()).toList(),
      };

  factory _PdfIndex.fromJson(Map<String, dynamic> json) => _PdfIndex(
        version: json['version'] as int? ?? 0,
        path: json['path']?.toString() ?? '',
        fileName: json['fileName']?.toString() ?? '',
        sizeBytes: json['sizeBytes'] as int? ?? 0,
        modifiedMillis: json['modifiedMillis'] as int? ?? 0,
        totalPageCount: json['totalPageCount'] as int? ?? 0,
        parsedPageCount: json['parsedPageCount'] as int? ?? 0,
        notice: json['notice']?.toString(),
        chunks: (json['chunks'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (item) => _PdfChunk.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(growable: false),
      );
}

class _PdfChunk {
  final int ordinal;
  final int pageNumber;
  final String text;
  final String heading;
  final bool tableLike;

  const _PdfChunk({
    required this.ordinal,
    required this.pageNumber,
    required this.text,
    required this.heading,
    required this.tableLike,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ordinal': ordinal,
        'pageNumber': pageNumber,
        'text': text,
        'heading': heading,
        'tableLike': tableLike,
      };

  factory _PdfChunk.fromJson(Map<String, dynamic> json) => _PdfChunk(
        ordinal: json['ordinal'] as int? ?? 0,
        pageNumber: json['pageNumber'] as int? ?? 0,
        text: json['text']?.toString() ?? '',
        heading: json['heading']?.toString() ?? '',
        tableLike: json['tableLike'] == true,
      );
}

class _RawPage {
  final int pageNumber;
  final List<String> lines;

  const _RawPage({required this.pageNumber, required this.lines});
}

class _Block {
  final String text;
  final String heading;
  final bool tableLike;

  const _Block({
    required this.text,
    required this.heading,
    required this.tableLike,
  });
}

class _ChunkDraft {
  final String text;
  final String heading;
  final bool tableLike;

  const _ChunkDraft({
    required this.text,
    required this.heading,
    required this.tableLike,
  });
}

class _ChunkRef {
  final _PdfIndex index;
  final _PdfChunk chunk;

  const _ChunkRef({required this.index, required this.chunk});
}

class _ScoredChunk {
  final _ChunkRef ref;
  final double score;

  const _ScoredChunk({required this.ref, required this.score});
}

class _DatedFile {
  final File file;
  final DateTime modified;

  const _DatedFile({required this.file, required this.modified});
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
