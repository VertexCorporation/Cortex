// lib/sync/storage_usage.dart
//
// On-device storage breakdown for Settings > Data & Sync, cache cleanup and
// management of files downloaded by cloud sync.

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/painting.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../chat/services/database.dart';
import 'codec.dart';

enum StorageCategory { chats, images, documents, audio, otherMedia, models, cache }

class StorageUsage {
  const StorageUsage(this.bytes);

  final Map<StorageCategory, int> bytes;

  int get total => bytes.values.fold(0, (a, b) => a + b);

  int operator [](StorageCategory c) => bytes[c] ?? 0;

  static const empty = StorageUsage({});
}

class DownloadedFile {
  const DownloadedFile({
    required this.path,
    required this.sizeBytes,
    required this.modified,
    required this.category,
  });

  final String path;
  final int sizeBytes;
  final DateTime modified;
  final StorageCategory category;

  String get name => p.basename(path);
}

class StorageUsageService {
  const StorageUsageService._();

  /// Folder that holds media downloaded from the cloud copy.
  static Future<Directory> syncedMediaDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'synced_media'));
  }

  static StorageCategory categoryOf(String path) {
    final mime = lookupMimeType(path) ?? '';
    if (mime.startsWith('image/')) return StorageCategory.images;
    if (mime.startsWith('audio/')) return StorageCategory.audio;
    if (mime.startsWith('video/')) return StorageCategory.otherMedia;
    final ext = p.extension(path).toLowerCase();
    const docs = {
      '.pdf', '.doc', '.docx', '.txt', '.md', '.rtf', '.csv', '.xls',
      '.xlsx', '.ppt', '.pptx', '.json', '.xml', '.html', '.epub', '.odt',
    };
    if (docs.contains(ext) || mime.startsWith('text/')) {
      return StorageCategory.documents;
    }
    return StorageCategory.otherMedia;
  }

  /// Scans what this account's chats reference plus models and caches.
  static Future<StorageUsage> scan() async {
    // Web has no local file system access for dart:io; report empty usage.
    if (kIsWeb) return StorageUsage.empty;
    final totals = <StorageCategory, int>{};
    void add(StorageCategory c, int n) => totals[c] = (totals[c] ?? 0) + n;

    add(StorageCategory.chats, await DbHelper().fileSizeBytes());

    final counted = <String>{};
    Future<void> countFile(String path, {StorageCategory? as}) async {
      if (path.isEmpty || SyncCodec.isRemoteUrl(path) || !counted.add(path)) {
        return;
      }
      try {
        final f = File(path);
        if (await f.exists()) add(as ?? categoryOf(path), await f.length());
      } catch (_) {}
    }

    try {
      final db = await DbHelper().db;
      final rows = await db.query('messages',
          columns: ['photoPath'],
          where: 'photoPath IS NOT NULL AND length(photoPath) > 0');
      for (final r in rows) {
        for (final path in SyncCodec.decodeAttachmentPaths(r['photoPath'])) {
          await countFile(path);
        }
      }
      final docs = await db.query('rag_documents', columns: ['filePath']);
      for (final r in docs) {
        await countFile((r['filePath'] as String?) ?? '',
            as: StorageCategory.documents);
      }
    } catch (_) {}

    // Synced media not (yet) referenced by a message.
    final synced = await syncedMediaDirectory();
    await for (final f in _files(synced)) {
      await countFile(f.path);
    }

    // Downloaded on-device models.
    for (final dir in await _modelRoots()) {
      await for (final f in _files(dir, maxDepth: 4)) {
        if (p.extension(f.path).toLowerCase() == '.gguf' && counted.add(f.path)) {
          add(StorageCategory.models, await f.length());
        }
      }
    }

    try {
      final tmp = await getTemporaryDirectory();
      await for (final f in _files(tmp, maxDepth: 6)) {
        add(StorageCategory.cache, await f.length());
      }
    } catch (_) {}

    return StorageUsage(totals);
  }

  /// Empties temporary files and in-memory image caches. Files touched in the
  /// last minute are skipped in case an upload or picker is still using them.
  static Future<int> clearCache() async {
    var freed = 0;
    try {
      final tmp = await getTemporaryDirectory();
      final cutoff = DateTime.now().subtract(const Duration(minutes: 1));
      await for (final f in _files(tmp, maxDepth: 6)) {
        try {
          final stat = await f.stat();
          if (stat.modified.isAfter(cutoff)) continue;
          await f.delete();
          freed += stat.size;
        } catch (_) {}
      }
    } catch (_) {}
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    return freed;
  }

  /// Files downloaded by sync, newest first.
  static Future<List<DownloadedFile>> downloadedFiles() async {
    if (kIsWeb) return const [];
    final dir = await syncedMediaDirectory();
    final out = <DownloadedFile>[];
    await for (final f in _files(dir)) {
      try {
        final stat = await f.stat();
        out.add(DownloadedFile(
          path: f.path,
          sizeBytes: stat.size,
          modified: stat.modified,
          category: categoryOf(f.path),
        ));
      } catch (_) {}
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// Removes downloaded copies. The chat keeps the reference in
  /// `remote_media`, so the file can be downloaded again by a later sync.
  static Future<void> deleteDownloaded(List<String> paths) async {
    if (paths.isEmpty) return;
    final db = await DbHelper().db;
    await db.transaction((txn) async {
      await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
      try {
        for (final path in paths) {
          final owners = await txn.query('remote_media',
              columns: ['messageUuid'],
              where: 'localPath = ?',
              whereArgs: [path]);
          await txn.update('remote_media', {'localPath': null},
              where: 'localPath = ?', whereArgs: [path]);
          for (final o in owners) {
            final rows = await txn.query('messages',
                columns: ['photoPath'],
                where: 'uuid = ?',
                whereArgs: [o['messageUuid']],
                limit: 1);
            if (rows.isEmpty) continue;
            final remaining = SyncCodec.decodeAttachmentPaths(
              rows.first['photoPath'],
            ).where((x) => x != path).toList();
            await txn.update(
              'messages',
              {'photoPath': SyncCodec.encodeAttachmentPaths(remaining)},
              where: 'uuid = ?',
              whereArgs: [o['messageUuid']],
            );
          }
        }
      } finally {
        await txn.update('sync_control', {'applying': 0}, where: 'id = 0');
      }
    });
    for (final path in paths) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  static Future<List<Directory>> _modelRoots() async {
    final roots = <Directory>[];
    try {
      roots.add(await getApplicationDocumentsDirectory());
    } catch (_) {}
    try {
      roots.add(await getApplicationSupportDirectory());
    } catch (_) {}
    return roots;
  }

  static Stream<File> _files(Directory dir, {int maxDepth = 2}) async* {
    if (!await dir.exists()) return;
    final queue = <(Directory, int)>[(dir, 0)];
    while (queue.isNotEmpty) {
      final (current, depth) = queue.removeLast();
      try {
        await for (final e in current.list(followLinks: false)) {
          if (e is File) {
            yield e;
          } else if (e is Directory && depth < maxDepth) {
            queue.add((e, depth + 1));
          }
        }
      } catch (_) {}
    }
  }
}
