// lib/sync/storage_usage.dart
//
// On-device storage breakdown for Settings > Data & Sync, cache cleanup and
// management of files downloaded by cloud sync.

import 'package:cortex/security/media_vault.dart';
import 'package:cortex/security/chat_vault.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../chat/services/database.dart';
import '../chat/services/document_artifacts.dart';
import '../library/backend/data/user.dart';
import '../space/store.dart';
import 'codec.dart';

enum StorageCategory {
  chats,
  images,
  documents,
  audio,
  otherMedia,
  models,
  cache,
}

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

/// A model file written by the downloader.
class DownloadedModel {
  const DownloadedModel({
    required this.path,
    required this.sizeBytes,
    required this.id,
    required this.registered,
  });

  final String path;
  final int sizeBytes;

  /// Catalog id encoded in the file name.
  final String id;

  /// False for leftovers: an abandoned download or a file that survived an
  /// earlier uninstall. They take up space but the app cannot use them.
  final bool registered;
}

class StorageUsageService {
  const StorageUsageService._();

  /// Folder that holds media downloaded from the cloud copy.
  static Future<Directory> syncedMediaDirectory() async {
    final account = DbHelper().accountId;
    final docs = await getApplicationDocumentsDirectory();
    return Directory(
      p.join(docs.path, 'synced_media', DbHelper.fileNameFor(account)),
    );
  }

  static StorageCategory categoryOf(String path) {
    final mime = lookupMimeType(path) ?? '';
    if (mime.startsWith('image/')) return StorageCategory.images;
    if (mime.startsWith('audio/')) return StorageCategory.audio;
    if (mime.startsWith('video/')) return StorageCategory.otherMedia;
    final ext = p.extension(path).toLowerCase();
    const docs = {
      '.pdf',
      '.doc',
      '.docx',
      '.txt',
      '.md',
      '.rtf',
      '.csv',
      '.xls',
      '.xlsx',
      '.ppt',
      '.pptx',
      '.json',
      '.xml',
      '.html',
      '.epub',
      '.odt',
    };
    if (docs.contains(ext) || mime.startsWith('text/')) {
      return StorageCategory.documents;
    }
    return StorageCategory.otherMedia;
  }

  /// Scans what this account's chats reference plus models and caches.
  static Future<StorageUsage> scan() async {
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
      final rows = await db.query(
        'messages',
        columns: ['photoPath'],
        where: 'photoPath IS NOT NULL AND length(photoPath) > 0',
      );
      for (final r in rows) {
        for (final path in SyncCodec.decodeAttachmentPaths(r['photoPath'])) {
          await countFile(path);
        }
      }
      final docs = await db.query('rag_documents', columns: ['filePath']);
      for (final r in docs) {
        await countFile(
          (r['filePath'] as String?) ?? '',
          as: StorageCategory.documents,
        );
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
        if (_isModel(f.path) && counted.add(f.path)) {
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

  /// Newer temporary files may belong to an upload, a share or a file pick
  /// that is still running.
  static const cacheGrace = Duration(minutes: 10);

  /// Empties temporary files and in-memory image caches. Files that a message
  /// points to are kept: an attachment stays in the temporary directory when
  /// its durable copy failed. [keep] holds further paths in use, such as
  /// attachments waiting in the composer.
  static Future<int> clearCache({Iterable<String> keep = const []}) async {
    // Names are compared, not paths: the app container can move on update.
    final inUse = {
      for (final path in await _referencedFiles()) p.basename(path),
      for (final path in keep) p.basename(path),
    };
    var freed = 0;
    final tmp = await getTemporaryDirectory();
    final cutoff = DateTime.now().subtract(cacheGrace);
    await for (final f in _files(tmp, maxDepth: 6)) {
      try {
        final stat = await f.stat();
        if (stat.modified.isAfter(cutoff)) continue;
        if (MediaVault.inUse(f.path) || inUse.contains(p.basename(f.path))) continue;
        await f.delete();
        freed += stat.size;
      } catch (_) {}
    }
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    return freed;
  }

  /// Local files referenced by the chats of every account on this device.
  /// Errors propagate: a failed read must not look like "nothing referenced".
  static Future<Set<String>> _referencedFiles() async {
    final paths = <String>{};
    Future<void> collect(Database db) async {
      final rows = await db.query(
        'messages',
        columns: ['photoPath'],
        where: 'photoPath IS NOT NULL AND length(photoPath) > 0',
      );
      for (final r in rows) {
        paths.addAll(SyncCodec.decodeAttachmentPaths(r['photoPath']));
      }
    }

    final own = await DbHelper().db;
    await collect(own);
    final docs = await getApplicationDocumentsDirectory();
    await for (final f in _files(docs, maxDepth: 0)) {
      final name = p.basename(f.path);
      if (!RegExp(r'^chat([_.].+)?\.sqlite$').hasMatch(name) ||
          p.equals(f.path, own.path)) {
        continue;
      }
      final other = MediaVault.enabled && !await ChatVault.plaintext(f)
          ? await ChatVault.readOnly(f)
          : await openDatabase(f.path, readOnly: true, singleInstance: false);
      try {
        await collect(other);
      } finally {
        await other.close();
      }
    }
    return paths;
  }

  /// Model files in the download directories, largest first. Models the user
  /// imported live elsewhere and are managed in the library.
  static Future<List<DownloadedModel>> downloadedModels() async {
    final registered = await UserModels.loadDownloadedModelPaths();
    final prefs = await SharedPreferences.getInstance();
    final out = <DownloadedModel>[];
    final seen = <String>{};
    for (final dir in await _downloadRoots()) {
      await for (final f in _files(dir, maxDepth: 4)) {
        if (!_isModel(f.path) || !seen.add(p.normalize(f.path))) continue;
        final id = p
            .split(p.relative(f.path, from: dir.path))
            .join('/')
            .replaceFirst(RegExp(r'\.gguf(\.tmp)?$'), '');
        // A running or paused download belongs to the download manager.
        if (prefs.containsKey('download_task_id_$id')) continue;
        try {
          out.add(
            DownloadedModel(
              path: f.path,
              sizeBytes: await f.length(),
              id: id,
              registered:
                  registered.containsKey(id) && f.path.endsWith('.gguf'),
            ),
          );
        } catch (_) {}
      }
    }
    return out..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
  }

  /// Documents Cortex created in this account's chats, newest first. Read
  /// from the chats, not the shared folder, which other accounts also use.
  static Future<List<DownloadedFile>> generatedDocuments() async {
    final store = SpaceStore(
      await DbHelper().db,
      await SharedPreferences.getInstance(),
      DbHelper().accountId,
      DocumentArtifactService.resolveShareableArtifact,
    );
    final root = await _documentRoot();
    final out = <DownloadedFile>[];
    if (!await root.exists()) return out;
    // Stored paths are canonical, so the root has to be as well.
    final canonical = await root.resolveSymbolicLinks();
    for (final file in await store.load()) {
      if (!p.isWithin(canonical, file.path)) continue;
      final stat = await File(file.path).stat();
      out.add(
        DownloadedFile(
          path: file.path,
          sizeBytes: stat.size,
          modified: stat.modified,
          category: StorageCategory.documents,
        ),
      );
    }
    return out;
  }

  /// Deletes a file returned by [downloadedModels] or [generatedDocuments].
  /// Anything outside their directories is refused.
  static Future<void> deleteLocalFile(String path) async {
    final file = File(p.normalize(path));
    if (!await file.exists()) return;
    final target = await file.resolveSymbolicLinks();
    Future<bool> inside(Directory dir) async =>
        await dir.exists() &&
        p.isWithin(await dir.resolveSymbolicLinks(), target);
    final account = DbHelper().accountId;
    var allowed =
        await inside(await _documentRoot()) &&
        (await generatedDocuments()).any((doc) => doc.path == target);
    if (!allowed && _isModel(target)) {
      for (final dir in await _downloadRoots()) {
        allowed = allowed || await inside(dir);
      }
    }
    if (!allowed || account != DbHelper().accountId) {
      throw ArgumentError('Not a downloaded file.');
    }
    await file.delete();
  }

  /// Files downloaded by sync, newest first.
  static Future<List<DownloadedFile>> downloadedFiles() async {
    final dir = await syncedMediaDirectory();
    final out = <DownloadedFile>[];
    await for (final f in _files(dir)) {
      try {
        final stat = await f.stat();
        out.add(
          DownloadedFile(
            path: f.path,
            sizeBytes: stat.size,
            modified: stat.modified,
            category: categoryOf(f.path),
          ),
        );
      } catch (_) {}
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// Removes downloaded copies. The chat keeps the reference in
  /// `remote_media`, so the file can be downloaded again by a later sync.
  static Future<void> deleteDownloaded(List<String> paths) async {
    if (paths.isEmpty) return;
    final account = DbHelper().accountId;
    final available = (await downloadedFiles()).map((f) => f.path).toSet();
    if (!paths.every(available.contains)) {
      throw ArgumentError('Invalid download');
    }
    final db = await DbHelper().db;
    if (account != DbHelper().accountId) throw StateError('Account changed');
    await db.transaction((txn) async {
      await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
      try {
        for (final path in paths) {
          final owners = await txn.query(
            'remote_media',
            columns: ['messageUuid'],
            where: 'localPath = ?',
            whereArgs: [path],
          );
          await txn.update(
            'remote_media',
            {'localPath': null},
            where: 'localPath = ?',
            whereArgs: [path],
          );
          for (final o in owners) {
            final rows = await txn.query(
              'messages',
              columns: ['photoPath'],
              where: 'uuid = ?',
              whereArgs: [o['messageUuid']],
              limit: 1,
            );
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
        await MediaVault.remove(path);
      } catch (_) {}
    }
  }

  static bool _isModel(String path) {
    final name = path.toLowerCase();
    return name.endsWith('.gguf') || name.endsWith('.gguf.tmp');
  }

  static Future<Directory> _documentRoot() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'Cortex', 'Documents'));
  }

  /// Android keeps downloaded models in app-specific external storage.
  @visibleForTesting
  static Future<Directory?> Function() externalDirectory = () async =>
      Platform.isAndroid ? getExternalStorageDirectory() : null;

  /// Directories the model downloader writes to.
  static Future<List<Directory>> _downloadRoots() async {
    final roots = <Directory>[];
    try {
      roots.add(await getApplicationSupportDirectory());
    } catch (_) {}
    try {
      final external = await externalDirectory();
      if (external != null) roots.add(external);
    } catch (_) {}
    return roots;
  }

  static Future<List<Directory>> _modelRoots() async {
    final roots = await _downloadRoots();
    try {
      roots.add(await getApplicationDocumentsDirectory());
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
