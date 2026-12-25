// lib/rag/offline_pdf.dart
//
// Tiny-model-safe PDF context engine for local/offline Cortex models.
//
// The LLM never parses the whole document. Code extracts pages, cleans layout
// noise, builds a persistent page-aware index, retrieves a few high-value
// excerpts, and only then gives that bounded evidence to the model.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'retrieval.dart';

part 'offline_pdf/index.dart';
part 'offline_pdf/selection.dart';
part 'offline_pdf/chunking.dart';

class OfflinePdfProfile {
  final int contextCharBudget;
  final int maxChunks;
  final int neighborRadius;

  const OfflinePdfProfile({
    required this.contextCharBudget,
    required this.maxChunks,
    required this.neighborRadius,
  });

  /// Cortex model sizes are approximately parameter counts in millions.
  /// Smaller models intentionally get LESS evidence, not more.
  factory OfflinePdfProfile.forModelSize(num? modelSize) {
    final size = modelSize?.toDouble() ?? 1500;
    if (size <= 800) {
      return const OfflinePdfProfile(
        contextCharBudget: 1200,
        maxChunks: 2,
        neighborRadius: 0,
      );
    }
    if (size <= 1500) {
      return const OfflinePdfProfile(
        contextCharBudget: 1750,
        maxChunks: 3,
        neighborRadius: 0,
      );
    }
    if (size <= 2500) {
      return const OfflinePdfProfile(
        contextCharBudget: 2400,
        maxChunks: 4,
        neighborRadius: 1,
      );
    }
    if (size <= 4000) {
      return const OfflinePdfProfile(
        contextCharBudget: 3100,
        maxChunks: 4,
        neighborRadius: 1,
      );
    }
    return const OfflinePdfProfile(
      contextCharBudget: 4000,
      maxChunks: 5,
      neighborRadius: 1,
    );
  }
}

class OfflinePdfContextService {
  OfflinePdfContextService({RagTokenizer? tokenizer})
      : _tokenizer = tokenizer ?? RagTokenizer();

  // Index format version. Increment when normalization/chunking changes.
  static const int _cacheVersion = 3;

  // One canonical index works for every model size. Switching 600M -> 2B does
  // not parse the PDF again; only retrieval/context budgeting changes.
  static const int _canonicalChunkChars = 850;
  static const int _longBlockOverlapChars = 80;

  // Mobile safety limits. They bound peak work without changing the source
  // file. A truncation notice is stored in the index when either cap is hit.
  static const int _maxPages = 1500;
  static const int _maxExtractedChars = 4 * 1024 * 1024;
  static const int _memoryCacheDocuments = 4;
  static const int _diskCacheDocuments = 12;

  final RagTokenizer _tokenizer;
  final Map<String, _PdfIndex> _memoryCache = <String, _PdfIndex>{};
  final Map<String, Future<_PdfIndex?>> _inFlight =
      <String, Future<_PdfIndex?>>{};

  Future<String?> buildContext({
    required String queryText,
    required List<String> pdfPaths,
    required num? modelSize,
  }) async {
    final paths = pdfPaths
        .where((path) => p.extension(path).toLowerCase() == '.pdf')
        .toSet()
        .toList(growable: false);
    if (paths.isEmpty) return null;

    final indexes = <_PdfIndex>[];

    // Deliberately sequential. Running several PDFium page extractors in
    // parallel creates avoidable RAM and thermal spikes on phones.
    for (final path in paths) {
      final index = await _loadOrBuildIndex(path);
      if (index != null) indexes.add(index);
    }
    if (indexes.isEmpty) return null;

    return _buildContextFromIndexes(
      queryText: queryText,
      indexes: indexes,
      profile: OfflinePdfProfile.forModelSize(modelSize),
    );
  }

  /// Deterministic test hook; exercises the production cleaner/chunker/
  /// retriever without requiring a binary PDF fixture or PDFium initialization.
  @visibleForTesting
  String? debugBuildContextFromPages({
    required String queryText,
    required List<String> pages,
    num? modelSize,
    String fileName = 'fixture.pdf',
  }) {
    if (pages.isEmpty) return null;
    final rawPages = <_RawPage>[
      for (var i = 0; i < pages.length; i++)
        _RawPage(pageNumber: i + 1, lines: _normalizeLines(pages[i])),
    ];
    final index = _indexRawPages(
      path: '/test/$fileName',
      fileName: fileName,
      sizeBytes: 0,
      modifiedMillis: 0,
      totalPageCount: pages.length,
      rawPages: rawPages,
      truncated: false,
    );
    return _buildContextFromIndexes(
      queryText: queryText,
      indexes: <_PdfIndex>[index],
      profile: OfflinePdfProfile.forModelSize(modelSize),
    );
  }

  String? _buildContextFromIndexes({
    required String queryText,
    required List<_PdfIndex> indexes,
    required OfflinePdfProfile profile,
  }) {
    final selected = _selectChunks(
      indexes: indexes,
      queryText: queryText,
      profile: profile,
    );

    // A scanned/image-only PDF may legitimately have no embedded text. Return
    // a small truthful status block instead of letting the model hallucinate.
    if (selected.isEmpty) {
      final notices = indexes
          .map((index) => index.notice)
          .whereType<String>()
          .where((notice) => notice.isNotEmpty)
          .toSet();
      if (notices.isEmpty) return null;
      return _renderStatus(notices, profile.contextCharBudget);
    }

    return _renderContext(selected, profile.contextCharBudget);
  }

  Future<_PdfIndex?> _loadOrBuildIndex(String path) async {
    final file = File(path);
    final FileStat stat;
    try {
      stat = await file.stat();
    } catch (_) {
      return null;
    }
    if (stat.type != FileSystemEntityType.file) return null;

    final fingerprint = _fingerprint(
      path: path,
      size: stat.size,
      modifiedMillis: stat.modified.millisecondsSinceEpoch,
    );

    final memory = _memoryCache[fingerprint];
    if (memory != null) return memory;

    final existingWork = _inFlight[fingerprint];
    if (existingWork != null) return existingWork;

    late Future<_PdfIndex?> future;
    future = _loadOrBuildIndexInternal(
      path: path,
      stat: stat,
      fingerprint: fingerprint,
    ).whenComplete(() => _inFlight.remove(fingerprint));
    _inFlight[fingerprint] = future;
    return future;
  }

  Future<_PdfIndex?> _loadOrBuildIndexInternal({
    required String path,
    required FileStat stat,
    required String fingerprint,
  }) async {
    final cached = await _readDiskCache(fingerprint);
    if (cached != null) {
      _remember(fingerprint, cached);
      return cached;
    }

    final built = await _extractAndIndex(
      path,
      sizeBytes: stat.size,
      modifiedMillis: stat.modified.millisecondsSinceEpoch,
    );
    if (built == null) return null;

    _remember(fingerprint, built);
    await _writeDiskCache(fingerprint, built);
    return built;
  }

  void _remember(String key, _PdfIndex index) {
    // Remove + insert gives this simple insertion-ordered Map LRU semantics.
    _memoryCache.remove(key);
    _memoryCache[key] = index;
    while (_memoryCache.length > _memoryCacheDocuments) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  Future<_PdfIndex?> _extractAndIndex(
    String path, {
    required int sizeBytes,
    required int modifiedMillis,
  }) async {
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(path);
      final totalPageCount = document.pages.length;
      final rawPages = <_RawPage>[];
      var extractedChars = 0;
      var truncated = false;

      for (var i = 0; i < totalPageCount; i++) {
        if (i >= _maxPages || extractedChars >= _maxExtractedChars) {
          truncated = true;
          break;
        }

        final page = document.pages[i];
        try {
          final rawText = await page.loadText();
          var text = rawText?.fullText ?? '';
          final remaining = _maxExtractedChars - extractedChars;
          if (text.length > remaining) {
            text = text.substring(0, remaining);
            truncated = true;
          }
          extractedChars += text.length;
          rawPages.add(
            _RawPage(
              pageNumber: page.pageNumber,
              lines: _normalizeLines(text),
            ),
          );
        } catch (e) {
          debugPrint(
            '[OfflinePdf] page ${page.pageNumber} extraction failed: $e',
          );
          rawPages.add(
            _RawPage(pageNumber: page.pageNumber, lines: const <String>[]),
          );
        }
      }

      if (rawPages.isEmpty) return null;
      return _indexRawPages(
        path: path,
        fileName: p.basename(path),
        sizeBytes: sizeBytes,
        modifiedMillis: modifiedMillis,
        totalPageCount: totalPageCount,
        rawPages: rawPages,
        truncated: truncated,
      );
    } catch (e) {
      debugPrint('[OfflinePdf] indexing failed for $path: $e');
      return null;
    } finally {
      if (document != null) await document.dispose();
    }
  }

  _PdfIndex _indexRawPages({
    required String path,
    required String fileName,
    required int sizeBytes,
    required int modifiedMillis,
    required int totalPageCount,
    required List<_RawPage> rawPages,
    required bool truncated,
  }) {
    final boilerplate = _detectRepeatedBoundaryLines(rawPages);
    final chunks = <_PdfChunk>[];
    var ordinal = 0;
    var pagesWithText = 0;

    for (final page in rawPages) {
      final cleaned = _cleanPage(page.lines, boilerplate);
      if (cleaned.isNotEmpty) pagesWithText++;
      for (final draft in _chunkPage(cleaned)) {
        chunks.add(
          _PdfChunk(
            ordinal: ordinal++,
            pageNumber: page.pageNumber,
            text: draft.text,
            heading: draft.heading,
            tableLike: draft.tableLike,
          ),
        );
      }
    }

    final notices = <String>[];
    final textlessPages = rawPages.length - pagesWithText;
    if (pagesWithText == 0) {
      notices.add(
        'No embedded text was detected. This PDF may be scanned or image-only and needs local OCR before its content can be answered reliably.',
      );
    } else if (textlessPages > rawPages.length ~/ 2) {
      notices.add(
        'Many pages contain no embedded text; some scanned/image-only pages may be unavailable without local OCR.',
      );
    }
    if (truncated) {
      notices.add(
        'Only a bounded portion of this very large PDF was indexed to protect device memory.',
      );
    }

    return _PdfIndex(
      version: _cacheVersion,
      path: path,
      fileName: fileName,
      sizeBytes: sizeBytes,
      modifiedMillis: modifiedMillis,
      totalPageCount: totalPageCount,
      parsedPageCount: rawPages.length,
      notice: notices.isEmpty ? null : notices.join(' '),
      chunks: chunks,
    );
  }

  Future<_PdfIndex?> _readDiskCache(String fingerprint) async {
    try {
      final directory = await _cacheDirectory();
      final file = File(p.join(directory.path, '$fingerprint.json'));
      if (!await file.exists()) return null;
      final value = jsonDecode(await file.readAsString());
      if (value is! Map) return null;
      final index = _PdfIndex.fromJson(Map<String, dynamic>.from(value));
      if (index.version != _cacheVersion) return null;
      return index;
    } catch (e) {
      debugPrint('[OfflinePdf] cache read failed: $e');
      return null;
    }
  }

  Future<void> _writeDiskCache(String fingerprint, _PdfIndex index) async {
    try {
      final directory = await _cacheDirectory();
      final file = File(p.join(directory.path, '$fingerprint.json'));
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(index.toJson()), flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
      await _pruneDiskCache(directory);
    } catch (e) {
      // Cache is an optimization, never a reason to fail document chat.
      debugPrint('[OfflinePdf] cache write failed: $e');
    }
  }

  Future<void> _pruneDiskCache(Directory directory) async {
    try {
      final files = await directory
          .list()
          .where((entity) => entity is File && entity.path.endsWith('.json'))
          .cast<File>()
          .toList();
      if (files.length <= _diskCacheDocuments) return;

      final dated = <_DatedFile>[];
      for (final file in files) {
        dated.add(_DatedFile(file: file, modified: (await file.stat()).modified));
      }
      dated.sort((a, b) => b.modified.compareTo(a.modified));
      for (final item in dated.skip(_diskCacheDocuments)) {
        await item.file.delete();
      }
    } catch (_) {
      // Best effort only.
    }
  }
}
