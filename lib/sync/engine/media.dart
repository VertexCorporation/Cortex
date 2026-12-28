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
    final name = await MediaVault.loadLabel(localPath);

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

  // A standalone Space item uses the existing owner-only media transport.
  // Reserve its ID namespace so it never appears in the chat timeline.
  Future<void> _pushSpace(Database db, SyncRunReport report) async {
    final local = await SharedPreferences.getInstance();
    final prefix = 'space.v1.$uid.';
    final hidden = local.getStringList('${prefix}hidden') ?? const <String>[];
    for (final path in local.getStringList('${prefix}added') ?? const <String>[]) {
      _checkpoint();
      if (!p.isAbsolute(path) ||
          await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) continue;
      final source = SpaceSource.uri(local, path);
      final key = sha256.convert(utf8.encode(source ?? path)).toString();
      if (hidden.contains(key) || source != null && !await SpaceSource.exists(source)) continue;
      final indexed = await db.query('remote_media', columns: ['sha256'],
          where: "messageUuid LIKE 'space-%' AND localPath = ?", whereArgs: [path], limit: 1);
      if (indexed.isNotEmpty) continue;
      final uploaded = await _ensureUploaded(db, path);
      if (uploaded == null) continue;
      final ref = uploaded.ref;
      final id = 'space-${ref.sha256}';
      final known = await db.query('remote_media',
          where: 'messageUuid = ? AND sha256 = ?', whereArgs: [id, ref.sha256]);
      if (known.isNotEmpty) continue;
      final payload = SyncCodec.messagePayload({
        'uuid': id, 'conversationId': '_space', 'isUser': 1, 'text': '',
      }, createdAt: (await File(path).lastModified()).millisecondsSinceEpoch, media: [ref]);
      _checkpoint();
      await remote.commit([RemoteWrite.set(SyncRemote.messages, id, payload)],
          docBytesDelta: utf8.encode(jsonEncode(payload)).length,
          mediaBytesDelta: uploaded.newBytes);
      await _indexSpace(db, id, ref, path);
      report.pushed++;
      if (uploaded.newBytes > 0) report.mediaUploaded++;
    }
  }

  Future<void> _restoreSpacePath(String path) async {
    _checkpoint();
    final local = await SharedPreferences.getInstance();
    final key = 'space.v1.$uid.restored';
    final paths = local.getStringList(key) ?? <String>[];
    if (!paths.contains(path) && !await local.setStringList(key, [...paths, path])) {
      throw StateError('space-index');
    }
  }

  Future<void> _indexSpace(DatabaseExecutor db, String id, SyncMediaRef ref, String? path) async {
    await db.insert('remote_media', {
      'messageUuid': id, 'sha256': ref.sha256, 'remotePath': ref.remotePath,
      'mime': ref.mime, 'sizeBytes': ref.sizeBytes, 'localPath': path,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  String _mediaFile(String sha, String? mime) {
    final ext = mime == null ? '' : (extensionFromMime(mime) ?? '');
    return ext.isEmpty ? sha : '$sha.$ext';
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
    var spaceChanged = false;
    var count = 0;
    Object? downloadFailure;
    for (final r in pending) {
      _checkpoint();
      final sha = r['sha256'] as String;
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          r['remotePath'] != remote.mediaPathFor(sha)) {
        continue;
      }
      final mime = r['mime'] as String?;
      final dest = File(p.join(dir.path, _mediaFile(sha, mime)));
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
      final space = await db.query('remote_media', where: 'messageUuid = ?',
          whereArgs: ['space-$sha'], limit: 1);
      if (space.isNotEmpty) {
        await _restoreSpacePath(dest.path);
        spaceChanged = true;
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
    if (spaceChanged || changed.isNotEmpty) onLocalDataChanged(changed);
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
