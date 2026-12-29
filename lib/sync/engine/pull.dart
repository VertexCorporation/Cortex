part of '../engine.dart';

extension _SyncEnginePull on SyncEngine {
  // ===========================================================================
  // Pull
  // ===========================================================================

  Future<int> _pull(String collection) async {
    var cursor = prefs.cursors[collection];
    var applied = 0;
    while (!_disposed) {
      _checkpoint();
      final page = await remote.pull(collection, cursor, limit: SyncEngine._pageSize);
      _checkpoint();
      if (page.docs.isEmpty) break;
      if (collection == SyncRemote.messages) {
        for (final doc in page.docs) {
          if (doc.deleted) continue;
          for (final ref in SyncCodec.mediaOf(doc.data)) {
            if (ref.name.isEmpty || !RegExp(r'^[a-f0-9]{64}$').hasMatch(ref.sha256) ||
                ref.remotePath != remote.mediaPathFor(ref.sha256)) continue;
            if (MediaVault.enabled) {
              final dir = await mediaDirectory();
              final path = p.join(dir.path, _mediaFile(ref.sha256, ref.mime));
              if (await File('$path.label').exists()) continue;
              await dir.create(recursive: true);
              await MediaVault.rememberLabel(path, ref.name, uid);
            }
          }
        }
      }
      final changes = _ChangeSet();
      final db = await database();
      await db.transaction((txn) async {
        await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
        try {
          for (final doc in page.docs) {
            if (collection == SyncRemote.conversations) {
              await _applyConversation(txn, doc, changes);
            } else {
              if (doc.data['conversationId'] == '_space') {
                for (final ref in SyncCodec.mediaOf(doc.data)) {
                  if (doc.deleted || doc.id != 'space-${ref.sha256}' ||
                      !RegExp(r'^[a-f0-9]{64}$').hasMatch(ref.sha256) ||
                      ref.remotePath != remote.mediaPathFor(ref.sha256)) continue;
                  final path = await _localPathForSha(txn, ref.sha256);
                  if (path != null) {
                    final local = await SharedPreferences.getInstance();
                    if (!(local.getStringList('space.v1.$uid.added') ?? []).contains(path)) {
                      await _restoreSpacePath(path);
                    }
                  }
                  await _indexSpace(txn, doc.id, ref, path);
                }
              } else {
                await _applyMessage(txn, doc, changes);
              }
            }
          }
          for (final conv in changes.touched) {
            await _renumber(txn, conv);
          }
        } finally {
          await txn.update('sync_control', {'applying': 0}, where: 'id = 0');
        }
      });
      await _deleteFiles(changes.filesToDelete);
      applied += page.docs.length;
      final last = page.docs.last;
      cursor = SyncCursor(last.updatedAtMicros, last.id);
      prefs.cursors[collection] = cursor;
      await prefs.save(uid);
      if (changes.changed.isNotEmpty || changes.reset) {
        onLocalDataChanged(changes.changed, reset: changes.reset);
      }
      if (!page.hasMore) break;
    }
    return applied;
  }

  Future<void> _pullApplyDeferred(String conversationId, {
    bool Function()? refreshGuard,
  }) => _serial(() async {
    void checkCurrent() {
      if (refreshGuard != null && !refreshGuard()) throw SyncCancelled();
    }
    checkCurrent();
    final db = await database();
    final rows = await db.query(
      'sync_inbox',
      where: 'conversationId = ?',
      whereArgs: [conversationId],
    );
    if (rows.isEmpty) return;
    if (refreshGuard == null && OpenConversationTracker.isOpen(conversationId)) return;
    checkCurrent();
    final changes = _ChangeSet();
    final docs =
        rows.map((r) {
            final payload =
                jsonDecode(r['payload'] as String) as Map<String, dynamic>;
            return (
              kind: r['kind'] as String,
              doc: RemoteDoc(
                r['entityId'] as String,
                (payload['data'] as Map).cast<String, Object?>(),
                (payload['t'] as num).toInt(),
              ),
            );
          }).toList()
          // Conversation documents first, then messages in server order.
          ..sort((a, b) {
            if (a.kind != b.kind) {
              return a.kind == SyncSchema.kindConversation ? -1 : 1;
            }
            return a.doc.updatedAtMicros.compareTo(b.doc.updatedAtMicros);
          });
    await db.transaction((txn) async {
      await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
      try {
        for (final item in docs) {
          checkCurrent();
          if (item.kind == SyncSchema.kindConversation) {
            await _applyConversation(txn, item.doc, changes,
                refreshing: refreshGuard == null ? null : conversationId);
          } else {
            await _applyMessage(txn, item.doc, changes,
                refreshing: refreshGuard == null ? null : conversationId);
          }
        }
        for (final conv in changes.touched) {
          await _renumber(txn, conv);
        }
        await txn.delete(
          'sync_inbox',
          where: 'conversationId = ?',
          whereArgs: [conversationId],
        );
        checkCurrent(); // Roll back the transaction if a stream started.
      } finally {
        await txn.update('sync_control', {'applying': 0}, where: 'id = 0');
      }
    });
    await _deleteFiles(changes.filesToDelete);
    if (changes.changed.isNotEmpty || changes.reset) {
      onLocalDataChanged(changes.changed, reset: changes.reset);
    }
  });

  Future<void> _defer(
    Transaction txn,
    String kind,
    RemoteDoc doc,
    String conversationId,
  ) async {
    await txn.insert('sync_inbox', {
      'kind': kind,
      'entityId': doc.id,
      'conversationId': conversationId,
      'payload': jsonEncode({
        'data': SyncEngine._stripServerFields(doc.data, keepDeviceId: true),
        't': doc.updatedAtMicros,
      }),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _applyConversation(
    Transaction txn,
    RemoteDoc doc,
    _ChangeSet changes, {
    String? refreshing,
  }) async {
    final id = doc.id;
    if (isFluxId(id) || await _blocked(txn, id)) return;
    final kind = SyncSchema.kindConversation;
    if (refreshing != id && OpenConversationTracker.isOpen(id)) {
      await _defer(txn, kind, doc, id);
      return;
    }
    final pending = await _pending(txn, kind, id);

    if (doc.deleted) {
      final media = await _localMediaOfConversation(txn, id);
      // The chat tombstone covers its messages; remember them as deleted so a
      // later re-enable does not send one tombstone per message.
      await txn.rawUpdate(
        '''
        UPDATE sync_state SET deleted = 1, hash = NULL
        WHERE kind = '${SyncSchema.kindMessage}'
          AND entityId IN (SELECT uuid FROM message_meta WHERE conversationId = ?)
      ''',
        [id],
      );
      await txn.delete(
        'messages',
        where: 'conversationId = ?',
        whereArgs: [id],
      );
      final removed = await txn.delete(
        'conversations',
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'sync_outbox',
        where: 'conversationId = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'sync_inbox',
        where: 'conversationId = ?',
        whereArgs: [id],
      );
      await _setState(txn, kind, id, hash: null, bytes: 0, deleted: true);
      changes.filesToDelete.addAll(media);
      if (removed > 0) changes.reset = true;
      return;
    }
    if (pending?.op == 'delete') return; // local deletion wins

    final payload = SyncEngine._stripServerFields(doc.data);
    final hash = SyncCodec.hashOf(payload);
    final state = await _state(txn, kind, id);
    if (state?.deleted == true) return; // deletion wins
    if (state?.hash == hash) return; // own echo / identical
    if (pending != null && pending.enqueuedAt > doc.updatedAtMicros ~/ 1000) {
      return; // newer local edit will be pushed
    }

    final row = SyncCodec.conversationRowFromRemote(payload);
    final updated = await txn.update(
      'conversations',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated == 0) {
      // Only new rows get an owner. An existing row keeps its own, even NULL:
      // enabling sync uploads every local chat, so being in this account's
      // cloud does not prove who wrote a chat already on this device.
      await txn.insert('conversations', {
        ...row,
        'ownerUid': uid,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      changes.reset = true; // a new chat appeared: the inbox must reload
    }
    if (pending != null) {
      await txn.delete(
        'sync_outbox',
        where: 'kind = ? AND entityId = ?',
        whereArgs: [kind, id],
      );
    }
    await _setState(
      txn,
      kind,
      id,
      hash: hash,
      bytes: SyncCodec.approximateBytes(payload),
      deleted: false,
    );
    changes.changed.add(id);
  }

  Future<void> _applyMessage(
    Transaction txn,
    RemoteDoc doc,
    _ChangeSet changes, {
    String? refreshing,
  }) async {
    final uuid = doc.id;
    final kind = SyncSchema.kindMessage;
    final convId = doc.data['conversationId'] as String?;
    if (convId == null || convId.isEmpty) return;
    if (isFluxId(convId) || await _blocked(txn, convId)) return;
    final collision = await txn.query(
      'messages',
      columns: ['uuid'],
      where: 'uuid = ? AND conversationId IS NOT ?',
      whereArgs: [uuid, convId],
      limit: 1,
    );
    if (collision.isNotEmpty) return;
    if (refreshing != convId && OpenConversationTracker.isOpen(convId)) {
      await _defer(txn, kind, doc, convId);
      return;
    }
    final convState = await _state(txn, SyncSchema.kindConversation, convId);
    if (convState?.deleted == true) return; // chat was deleted
    final convPending = await _pending(
      txn,
      SyncSchema.kindConversation,
      convId,
    );
    if (convPending?.op == 'delete') return;

    final pending = await _pending(txn, kind, uuid);

    if (doc.deleted) {
      await txn.delete('messages', where: 'uuid = ?', whereArgs: [uuid]);
      await txn.delete('message_meta', where: 'uuid = ?', whereArgs: [uuid]);
      await txn.delete(
        'remote_media',
        where: 'messageUuid = ?',
        whereArgs: [uuid],
      );
      if (pending != null) {
        await txn.delete(
          'sync_outbox',
          where: 'kind = ? AND entityId = ?',
          whereArgs: [kind, uuid],
        );
      }
      await _setState(txn, kind, uuid, hash: null, bytes: 0, deleted: true);
      changes.touched.add(convId);
      changes.changed.add(convId);
      return;
    }
    if (pending?.op == 'delete') return;

    final payload = SyncEngine._stripServerFields(doc.data);
    final hash = SyncCodec.hashOf(payload);
    final state = await _state(txn, kind, uuid);
    if (state?.deleted == true) return;
    if (state?.hash == hash) return;
    if (pending != null && pending.enqueuedAt > doc.updatedAtMicros ~/ 1000) {
      return;
    }

    final createdAt = (payload['createdAt'] as num?)?.toInt() ?? 0;

    // A message can arrive before its chat document (e.g. the chat row was
    // in a later page); create a placeholder that the chat doc will fill.
    final convRows = await txn.query(
      'conversations',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [convId],
      limit: 1,
    );
    if (convRows.isEmpty) {
      await txn.insert('conversations', {
        'id': convId,
        'ownerUid': uid,
        'title': 'New Chat',
        'lastMessageDate': createdAt,
        'createdAt': createdAt,
        'updatedAt': createdAt,
      });
      changes.reset = true;
    }

    await txn.rawInsert(
      'INSERT OR REPLACE INTO message_meta (uuid, conversationId, createdAt) VALUES (?, ?, ?)',
      [uuid, convId, createdAt],
    );

    final existing = await txn.query(
      'messages',
      columns: ['photoPath'],
      where: 'uuid = ?',
      whereArgs: [uuid],
      limit: 1,
    );
    final existingPaths = existing.isEmpty
        ? const <String>[]
        : SyncCodec.decodeAttachmentPaths(existing.first['photoPath']);

    final urls = prefs.syncMedia ? SyncCodec.urlsOf(payload) : const <String>[];
    final media = SyncCodec.mediaOf(payload);
    List<String> paths;
    if (urls.isEmpty && media.isEmpty) {
      // The sender did not sync attachments: keep whatever we have locally.
      paths = existingPaths;
    } else {
      paths = [];
      for (final ref in media) {
        final local = await _localPathForSha(txn, ref.sha256);
        if (local != null) {
          paths.add(local);
        } else {
          await txn.insert('remote_media', {
            'messageUuid': uuid,
            'sha256': ref.sha256,
            'remotePath': ref.remotePath,
            'mime': ref.mime,
            'sizeBytes': ref.sizeBytes,
            'localPath': null,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      paths.addAll(urls);
    }

    final row = SyncCodec.messageRowFromRemote(
      payload,
      idx: _tempIdx--,
      localPaths: paths,
    );
    if (existing.isEmpty) {
      await txn.insert('messages', row);
    } else {
      final update = Map<String, Object?>.from(row)..remove('idx');
      await txn.update(
        'messages',
        update,
        where: 'uuid = ?',
        whereArgs: [uuid],
      );
    }
    if (pending != null) {
      await txn.delete(
        'sync_outbox',
        where: 'kind = ? AND entityId = ?',
        whereArgs: [kind, uuid],
      );
    }
    await _setState(
      txn,
      kind,
      uuid,
      hash: hash,
      bytes: SyncCodec.approximateBytes(payload),
      deleted: false,
    );
    changes.touched.add(convId);
    changes.changed.add(convId);
  }

  /// Rewrites `idx` 0..n-1 in creation order. A two-step update keeps the
  /// UNIQUE(conversationId, idx) index satisfied at every statement.
  Future<void> _renumber(Transaction txn, String conversationId) async {
    final rows = await txn.rawQuery(
      '''
      SELECT m.id FROM messages m
      LEFT JOIN message_meta mm ON mm.uuid = m.uuid
      WHERE m.conversationId = ?
      ORDER BY COALESCE(mm.createdAt, m.ts, 0), m.uuid
    ''',
      [conversationId],
    );
    await txn.rawUpdate(
      'UPDATE messages SET idx = -2000000000 - id WHERE conversationId = ?',
      [conversationId],
    );
    final batch = txn.batch();
    for (var i = 0; i < rows.length; i++) {
      batch.update(
        'messages',
        {'idx': i},
        where: 'id = ?',
        whereArgs: [rows[i]['id']],
      );
    }
    await batch.commit(noResult: true);
  }
}
