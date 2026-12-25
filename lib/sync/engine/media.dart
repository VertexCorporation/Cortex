part of '../engine.dart';

extension _SyncEngineMedia on SyncEngine {
  // ===========================================================================
  // Media
  // ===========================================================================

  Future<({SyncMediaRef ref, int newBytes})?> _ensureUploaded(
    Database db,
    String localPath,
  ) async {
    final file = await MediaVault.open(File(localPath), expected: uid);
    if (!await file.exists()) return null;
    final size = await file.length();
    if (size >= 50 * 1024 * 1024) throw StateError('sync-media-size');
    final stored = File(MediaVault.persistent(localPath));
    final modified = (await stored.lastModified()).millisecondsSinceEpoch;
    final mime = lookupMimeType(localPath) ?? 'application/octet-stream';
    final name = p.basename(localPath);

    final known = await db.query(
      'media_blobs',
      where: 'localPath = ?',
      whereArgs: [localPath],
      limit: 1,
    );
    String sha;
    if (known.isNotEmpty &&
        known.first['sizeBytes'] == size &&
        known.first['modifiedMs'] == modified) {
      sha = known.first['sha256'] as String;
      final remotePath = known.first['remotePath'] as String?;
      if (remotePath != null && (known.first['uploadedAt'] as int? ?? 0) > 0) {
        return (
          ref: SyncMediaRef(
            sha256: sha,
            remotePath: remotePath,
            mime: mime,
            sizeBytes: size,
            name: name,
          ),
          newBytes: 0,
        );
      }
    } else {
      sha = (await sha256.bind(file.openRead()).first).toString();
    }

    final remotePath = remote.mediaPathFor(sha);
    var newBytes = 0;
    // Same content uploaded before (from this file, another file, or another
    // device): reuse it instead of uploading again.
    final sameContent = await db.query(
      'media_blobs',
      where: 'sha256 = ? AND uploadedAt > 0',
      whereArgs: [sha],
      limit: 1,
    );
    if (sameContent.isEmpty && !await remote.mediaExists(remotePath)) {
      _checkActive();
      await remote.uploadMedia(file, remotePath, mime);
      newBytes = size;
    }
    await db.insert('media_blobs', {
      'localPath': localPath,
      'sha256': sha,
      'sizeBytes': size,
      'modifiedMs': modified,
      'remotePath': remotePath,
      'uploadedAt': SyncEngine._nowMs(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return (
      ref: SyncMediaRef(
        sha256: sha,
        remotePath: remotePath,
        mime: mime,
        sizeBytes: size,
        name: name,
      ),
      newBytes: newBytes,
    );
  }

  Future<String?> _localPathForSha(DatabaseExecutor db, String sha) async {
    final rows = await db.rawQuery(
      '''
      SELECT localPath FROM media_blobs WHERE sha256 = ?
      UNION ALL
      SELECT localPath FROM remote_media WHERE sha256 = ? AND localPath IS NOT NULL
    ''',
      [sha, sha],
    );
    for (final r in rows) {
      final path = r['localPath'] as String?;
      if (path != null && await File(path).exists()) return path;
    }
    return null;
  }

  /// Downloads media referenced by synced messages and attaches it.
  Future<int> _downloadPendingMedia({required int limit}) async {
    final db = await database();
    final pending = await db.rawQuery(
      '''
      SELECT sha256, MIN(remotePath) AS remotePath, MIN(mime) AS mime
      FROM remote_media WHERE localPath IS NULL
      GROUP BY sha256 LIMIT ?
    ''',
      [limit],
    );
    if (pending.isEmpty) return 0;
    final dir = await mediaDirectory();
    final changed = <String>{};
    var count = 0;
    Object? downloadFailure;
    for (final r in pending) {
      if (_disposed) break;
      final sha = r['sha256'] as String;
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          r['remotePath'] != remote.mediaPathFor(sha)) {
        continue;
      }
      final mime = r['mime'] as String?;
      final ext = mime == null ? '' : (extensionFromMime(mime) ?? '');
      final dest = File(p.join(dir.path, ext.isEmpty ? sha : '$sha.$ext'));
      try {
        if (!await dest.exists()) {
          await MediaVault.download(dest, uid, (file) => remote.downloadMedia(r['remotePath'] as String, file));
          count++;
        }
      } catch (e) {
        downloadFailure ??= e;
        debugPrint('[Sync] media download failed');
        continue;
      }
      await db.transaction((txn) async {
        await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
        try {
          final owners = await txn.query(
            'remote_media',
            columns: ['messageUuid'],
            where: 'sha256 = ? AND localPath IS NULL',
            whereArgs: [sha],
          );
          await txn.update(
            'remote_media',
            {'localPath': dest.path},
            where: 'sha256 = ?',
            whereArgs: [sha],
          );
          for (final o in owners) {
            final uuid = o['messageUuid'] as String;
            final msg = await txn.query(
              'messages',
              columns: ['photoPath', 'conversationId'],
              where: 'uuid = ?',
              whereArgs: [uuid],
              limit: 1,
            );
            if (msg.isEmpty) continue;
            final paths = SyncCodec.decodeAttachmentPaths(
              msg.first['photoPath'],
            );
            if (paths.contains(dest.path)) continue;
            await txn.update(
              'messages',
              {
                'photoPath': SyncCodec.encodeAttachmentPaths([
                  dest.path,
                  ...paths,
                ]),
              },
              where: 'uuid = ?',
              whereArgs: [uuid],
            );
            changed.add(msg.first['conversationId'] as String);
          }
        } finally {
          await txn.update('sync_control', {'applying': 0}, where: 'id = 0');
        }
      });
    }
    if (changed.isNotEmpty) onLocalDataChanged(changed);
    if (downloadFailure != null) throw downloadFailure;
    return count;
  }

  Future<void> _mediaDeleteLocalOnly() => _serial(() async {
    await _wipeLocalChats();
    prefs.cursors.clear();
    await prefs.save(uid);
    onLocalDataChanged(const {}, reset: true);
  });
}
