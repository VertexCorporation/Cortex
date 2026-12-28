part of '../engine.dart';

extension _SyncEngineCleanup on SyncEngine {
  Future<void> _cleanupDeleteCloudOnly() => _serial(() async {
    await remote.deleteCloudData(wipeEverywhere: false);
    prefs.enabled = false;
    prefs.cursors.clear();
    await prefs.save(uid);
    await applyCaptureFlag();
    final db = await database();
    await db.transaction((txn) async {
      await txn.delete('sync_outbox');
      await txn.delete('sync_inbox');
      await txn.delete('sync_state');
      await txn.delete('remote_media', where: "messageUuid LIKE 'space-%'");
      await txn.update('media_blobs', {'uploadedAt': 0, 'remotePath': null});
    });
  });

  Future<void> _cleanupDeleteEverywhere() => _serial(() async {
    await remote.deleteCloudData(wipeEverywhere: true);
    final state = await remote.readState();
    await _wipeLocalChats();
    prefs.knownWipeEpoch = state.wipeEpoch;
    prefs.cursors.clear();
    await prefs.save(uid);
    onLocalDataChanged(const {}, reset: true);
  });

  Future<void> _wipeLocalChats() async {
    final db = await database();
    final mediaRows = await db.query(
      'messages',
      columns: ['photoPath'],
      where: 'photoPath IS NOT NULL AND conversationId IN (SELECT id FROM conversations WHERE ownerUid = ?)',
      whereArgs: [uid],
    );
    final local = await SharedPreferences.getInstance();
    final restoredKey = 'space.v1.$uid.restored';
    final files = <String>{
      ...?local.getStringList(restoredKey),
      for (final r in mediaRows)
        ...SyncCodec.decodeAttachmentPaths(r['photoPath'])
            .where((p) => !SyncCodec.isRemoteUrl(p)),
    };
    await db.transaction((txn) async {
      await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
      try {
        const own = 'SELECT id FROM conversations WHERE ownerUid = ?';
        await txn.delete(
          'message_meta',
          where:
              'uuid IN (SELECT uuid FROM messages WHERE conversationId IN ($own))',
          whereArgs: [uid],
        );
        await txn.delete(
          'messages',
          where: 'conversationId IN ($own)',
          whereArgs: [uid],
        );
        await txn.delete(
          'conversations',
          where: 'ownerUid = ?',
          whereArgs: [uid],
        );
        await txn.delete('recent_models');
        await txn.delete('sync_outbox');
        await txn.delete('sync_inbox');
        await txn.delete('sync_state');
        await txn.delete('remote_media');
        await txn.delete('media_blobs');
      } finally {
        await txn.update('sync_control', {'applying': 0}, where: 'id = 0');
      }
    });
    await local.remove(restoredKey);
    await _deleteFiles(files);
  }

  Future<List<String>> _localMediaOfConversation(
    DatabaseExecutor db,
    String conversationId,
  ) async {
    final rows = await db.query(
      'messages',
      columns: ['photoPath'],
      where: 'conversationId = ? AND photoPath IS NOT NULL AND length(photoPath) > 0',
      whereArgs: [conversationId],
    );
    return [
      for (final r in rows)
        ...SyncCodec.decodeAttachmentPaths(r['photoPath'])
            .where((p) => !SyncCodec.isRemoteUrl(p)),
    ];
  }

  Future<void> _deleteFiles(Iterable<String> paths) async {
    if (paths.isEmpty) return;
    final db = await database();
    final remaining = await db.query(
      'messages',
      columns: ['photoPath'],
      where: 'photoPath IS NOT NULL',
    );
    final local = await SharedPreferences.getInstance();
    final used = {
      ...?local.getStringList('space.v1.$uid.added'),
      ...?local.getStringList('space.v1.$uid.restored'),
      for (final row in remaining)
        ...SyncCodec.decodeAttachmentPaths(row['photoPath']),
    };
    for (final path in paths) {
      if (used.contains(path)) continue;
      try {
        await MediaVault.remove(path);
      } catch (e) {
        debugPrint('[Sync] could not delete local media');
      }
    }
  }
}
