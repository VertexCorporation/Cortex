part of '../engine.dart';

extension _SyncEnginePush on SyncEngine {
  // ===========================================================================
  // Push
  // ===========================================================================

  Future<void> _push(SyncRunReport report) async {
    final db = await database();
    for (var round = 0; round < 50 && !_disposed; round++) {
      final now = SyncEngine._nowMs();
      final due = await db.query(
        'sync_outbox',
        where: 'nextAttemptAt <= ?',
        whereArgs: [now],
        orderBy: 'enqueuedAt',
        limit: SyncEngine._pushBatch,
      );
      if (due.isEmpty) return;

      final prepared = <_Prepared>[];
      var mediaDelta = 0;
      for (final raw in due) {
        _checkpoint();
        final entry = _OutboxEntry.fromRow(raw);
        try {
          final prep = await _prepare(db, entry, due, report);
          if (prep == null) {
            // Let other chats progress even when a full page is still settling.
            await db.update('sync_outbox', {
              'nextAttemptAt': entry.enqueuedAt + SyncEngine._openChatSettle.inMilliseconds,
            }, where: 'kind = ? AND entityId = ? AND enqueuedAt = ?',
              whereArgs: [entry.kind, entry.entityId, entry.enqueuedAt]);
            continue;
          }
          mediaDelta += prep.mediaBytesAdded;
          prepared.add(prep);
        } on SyncPermanentError {
          rethrow;
        } catch (e) {
          await _backoff(db, [entry], e);
        }
      }
      _checkpoint();
      if (prepared.isEmpty) {
        if (due.length < SyncEngine._pushBatch) return;
        continue;
      }

      final writes = [
        for (final p in prepared)
          if (p.write != null) p.write!,
      ];
      var docDelta = 0;
      for (final p in prepared) {
        if (p.write != null) docDelta += p.bytes - p.previousBytes;
      }

      try {
        _checkActive();
        await remote.commit(
          writes,
          docBytesDelta: docDelta,
          mediaBytesDelta: mediaDelta,
        );
      } on SyncPermanentError {
        rethrow;
      } catch (e) {
        await _backoff(db, prepared.map((p) => p.entry).toList(), e);
        rethrow;
      }

      await db.transaction((txn) async {
        for (final p in prepared) {
          if (p.write != null) {
            await _setState(
              txn,
              p.entry.kind,
              p.entry.entityId,
              hash: p.hash,
              bytes: p.bytes,
              deleted: p.deleted,
            );
          }
          if (p.mediaFailure != null) {
            // Store the successful text revision and retain the attachment
            // retry in the very same transaction. Never clear a newer edit.
            await _backoff(txn, [p.entry], p.mediaFailure!);
            continue;
          }
          // Only remove the queue row if no newer change arrived meanwhile.
          await txn.delete(
            'sync_outbox',
            where: 'kind = ? AND entityId = ? AND enqueuedAt = ?',
            whereArgs: [p.entry.kind, p.entry.entityId, p.entry.enqueuedAt],
          );
        }
      });
      report.pushed += writes.length;
      report.skippedUnchanged += prepared.length - writes.length;
      if (due.length < SyncEngine._pushBatch) return;
    }
  }

  Future<_Prepared?> _prepare(
    Database db,
    _OutboxEntry entry,
    List<Map<String, Object?>> batch,
    SyncRunReport report,
  ) async {
    if (isFluxId(entry.conversationId) || isFluxId(entry.entityId)) {
      return _Prepared.drop(entry);
    }
    final state = await _state(db, entry.kind, entry.entityId);
    final previousBytes = state?.bytes ?? 0;

    if (entry.kind == SyncSchema.kindConversation) {
      final rows = await db.query(
        'conversations',
        where: 'id = ?',
        whereArgs: [entry.entityId],
        limit: 1,
      );
      if (entry.op == 'delete' || rows.isEmpty) {
        // Never reached the server: nothing to delete there.
        if (state == null || state.deleted) return _Prepared.drop(entry);
        final payload = SyncCodec.tombstone(entry.entityId);
        return _Prepared(
          entry,
          RemoteWrite.set(SyncRemote.conversations, entry.entityId, payload),
          hash: null,
          bytes: 0,
          previousBytes: previousBytes,
          deleted: true,
        );
      }
      if (!_mayUpload(rows.first['ownerUid'])) return _Prepared.drop(entry);
      final payload = SyncCodec.conversationPayload(rows.first);
      final hash = SyncCodec.hashOf(payload);
      if (state != null && !state.deleted && state.hash == hash) {
        return _Prepared.drop(entry);
      }
      return _Prepared(
        entry,
        RemoteWrite.set(SyncRemote.conversations, entry.entityId, payload),
        hash: hash,
        bytes: SyncCodec.approximateBytes(payload),
        previousBytes: previousBytes,
        deleted: false,
      );
    }

    // ---- message ----
    // Bound the SQLite cursor before transferring a large local response
    // across Android's CursorWindow. The codec applies the final UTF-8 cap.
    final rows = await db.rawQuery('''
      SELECT uuid, conversationId, ts, photoPath, isUser, model, isReported,
             includeInContext, webSearchSources, toolSteps, isIncomplete,
             flowParticipant,
             CASE WHEN length(CAST(text AS BLOB)) > ?
                  THEN substr(CAST(text AS BLOB), 1, ?)
                  ELSE text END AS text,
             length(CAST(text AS BLOB)) > ? AS exceedsSyncLimit
      FROM messages WHERE uuid = ? LIMIT 1
    ''', [kMaxSyncedTextChars, kMaxSyncedTextChars + 4,
          kMaxSyncedTextChars, entry.entityId]);
    if (entry.op == 'delete' || rows.isEmpty) {
      if (state == null || state.deleted) return _Prepared.drop(entry);
      // When the whole chat is being deleted, the chat tombstone tells other
      // devices everything; the message docs can be hard-deleted, which is
      // ~9x cheaper than writing a tombstone for each.
      final convId = entry.conversationId;
      final chatGone =
          convId != null &&
          batch.any(
            (r) =>
                r['kind'] == SyncSchema.kindConversation &&
                r['entityId'] == convId &&
                r['op'] == 'delete',
          );
      if (chatGone) {
        return _Prepared(
          entry,
          RemoteWrite.delete(SyncRemote.messages, entry.entityId),
          hash: null,
          bytes: 0,
          previousBytes: previousBytes,
          deleted: true,
        );
      }
      final payload = SyncCodec.tombstone(
        entry.entityId,
        conversationId: convId,
      );
      return _Prepared(
        entry,
        RemoteWrite.set(SyncRemote.messages, entry.entityId, payload),
        hash: null,
        bytes: 0,
        previousBytes: previousBytes,
        deleted: true,
      );
    }

    final row = Map<String, Object?>.of(rows.first);
    final rawText = row['text'];
    if (rawText is List<int>) {
      // Four extra bytes keep any partial UTF-8 tail beyond the codec cap.
      row['text'] = utf8.decode(rawText, allowMalformed: true);
    }
    final convId = row['conversationId'] as String?;
    if (isFluxId(convId)) return _Prepared.drop(entry);
    // Before the attachments: _ensureUploaded sends files right away.
    final chat = await db.query(
      'conversations',
      columns: ['ownerUid'],
      where: 'id = ?',
      whereArgs: [convId],
      limit: 1,
    );
    if (chat.isEmpty || !_mayUpload(chat.first['ownerUid'])) {
      return _Prepared.drop(entry);
    }

    // Do not upload a response that is still streaming into the open chat;
    // try again once it settles. This also debounces rapid re-saves.
    if (OpenConversationTracker.isOpen(convId) &&
        SyncEngine._nowMs() - entry.enqueuedAt < SyncEngine._openChatSettle.inMilliseconds) {
      return null;
    }

    final metaRows = await db.query(
      'message_meta',
      columns: ['createdAt'],
      where: 'uuid = ?',
      whereArgs: [entry.entityId],
      limit: 1,
    );
    final createdAt = metaRows.isNotEmpty
        ? (metaRows.first['createdAt'] as num).toInt()
        : (row['ts'] as num?)?.toInt() ?? SyncEngine._nowMs();

    final paths = SyncCodec.decodeAttachmentPaths(row['photoPath']);
    // Attachment URLs can include private access parameters.
    final urls = prefs.syncMedia
        ? paths.where(SyncCodec.isRemoteUrl).toList()
        : const <String>[];
    final media = <SyncMediaRef>[];
    var mediaAdded = 0;
    Object? mediaFailure;
    if (prefs.syncMedia) {
      for (final path in paths.where((p) => !SyncCodec.isRemoteUrl(p))) {
        try {
          if (media.length >= 20) throw StateError('sync-media-count');
          final uploaded = await _ensureUploaded(db, path);
          if (uploaded == null) continue; // file no longer on disk
          media.add(uploaded.ref);
          mediaAdded += uploaded.newBytes;
          if (uploaded.newBytes > 0) report.mediaUploaded++;
        } on SyncPermanentError {
          rethrow;
        } catch (error) {
          _checkActive();
          // Only create a first text revision. An incomplete edit must
          // never replace a message already backed up with all its files.
          if (state != null || (row['text'] as String? ?? '').isEmpty) rethrow;
          mediaFailure = error;
          break;
        }
      }
    }

    final payload = SyncCodec.messagePayload(
      row,
      createdAt: createdAt,
      media: media,
      urls: urls,
    );
    if (row['exceedsSyncLimit'] == 1) payload['textTruncated'] = true;
    final hash = SyncCodec.hashOf(payload);
    if (state != null && !state.deleted && state.hash == hash) {
      return _Prepared.drop(entry);
    }
    return _Prepared(
      entry,
      RemoteWrite.set(SyncRemote.messages, entry.entityId, payload),
      hash: hash,
      bytes: SyncCodec.approximateBytes(payload),
      previousBytes: previousBytes,
      deleted: false,
      mediaBytesAdded: mediaAdded,
      mediaFailure: mediaFailure,
    );
  }

  /// Whether a chat with this `ownerUid` may go to this account's cloud.
  bool _mayUpload(Object? ownerUid) => ownerUid == uid;

  Future<bool> _blocked(DatabaseExecutor db, String id) async {
    final rows = await db.query(
      'conversations',
      columns: ['ownerUid'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty && !_mayUpload(rows.first['ownerUid']);
  }

  Future<void> _backoff(
    DatabaseExecutor db,
    List<_OutboxEntry> entries,
    Object error,
  ) async {
    final rnd = Random();
    final batch = db.batch();
    for (final e in entries) {
      final attempts = e.attempts + 1;
      final base = min(3600, 5 * pow(2, min(attempts, 10)).toInt());
      final delayMs = base * 1000 + rnd.nextInt(5000);
      batch.update(
        'sync_outbox',
        {
          'attempts': attempts,
          'nextAttemptAt': SyncEngine._nowMs() + delayMs,
          'lastError': error.runtimeType.toString(),
        },
        where: 'kind = ? AND entityId = ? AND enqueuedAt = ?',
        whereArgs: [e.kind, e.entityId, e.enqueuedAt],
      );
    }
    await batch.commit(noResult: true);
  }
}
