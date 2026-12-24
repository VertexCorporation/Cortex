import 'package:cortex/chat/flux.dart';
// lib/sync/engine.dart
//
// Offline-first sync between the local SQLite history and the account's cloud
// copy. SQLite stays the source of truth for the UI; the engine only moves
// changes:
//
//   push  — drains `sync_outbox` (filled by triggers, see schema.dart). Each
//           row is re-read, encoded and hashed; if the hash equals what the
//           server already has (`sync_state`), no write is made. This is what
//           keeps `saveCurrentMessages` (delete + re-insert of a whole chat)
//           from turning into a full re-upload.
//   pull  — paged delta queries on `updatedAt > cursor`; never listeners.
//
// Conflict rules
//   * Deletion wins: a tombstone (local or remote) is never undone by an
//     older or concurrent edit, so deleted chats cannot reappear.
//   * Otherwise last writer wins per document (local pending change time vs
//     server `updatedAt`).
//   * Messages are keyed by their uuid and ordered by `message_meta.createdAt`
//     so two devices appending to the same chat interleave without loss or
//     duplication.
//   * Remote changes to the chat that is open on screen are parked in
//     `sync_inbox` and applied after it closes.
//
// Ownership
//   * A database can hold chats of several accounts (see DbHelper). Chats whose
//     `ownerUid` is another account are never uploaded; chats with an unknown
//     owner (NULL) stay on the device until ownership is established.
//     `_prepare` enforces this for every queued change, because the triggers
//     do not know who is signed in.

import 'package:cortex/security/media_vault.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'codec.dart';
import 'open_conversation.dart';
import 'preferences.dart';
import 'remote.dart';
import 'schema.dart';

typedef LocalChangeCallback = void Function(
  Set<String> conversationIds, {
  bool reset,
});

class SyncRunReport {
  int pulled = 0;
  int pushed = 0;
  int skippedUnchanged = 0;
  int mediaUploaded = 0;
  int mediaDownloaded = 0;

  @override
  String toString() =>
      'pulled=$pulled pushed=$pushed skipped=$skippedUnchanged '
      'mediaUp=$mediaUploaded mediaDown=$mediaDownloaded';
}

class SyncEngine {
  SyncEngine({
    required this.uid,
    required this.remote,
    required this.prefs,
    required this._database,
    required this.mediaDirectory,
    required this.onLocalDataChanged,
  });

  final String uid;
  final SyncRemote remote;
  final SyncPreferences prefs;
  final Future<Database> Function() _database;

  void _checkActive() {
    if (_disposed) throw StateError('Inactive sync engine');
  }

  Future<Database> database() async {
    _checkActive();
    final db = await _database();
    _checkActive();
    return db;
  }

  final Future<Directory> Function() mediaDirectory;
  final LocalChangeCallback onLocalDataChanged;

  static const int _pageSize = 300;
  static const int _pushBatch = 300;
  static const Duration _openChatSettle = Duration(seconds: 8);

  Future<void> _tail = Future<void>.value();
  int _tempIdx = -1000000000;
  bool _disposed = false;

  /// Runs [op] after every previously scheduled engine operation.
  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _tail.then((_) {
      _checkActive();
      return op();
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void dispose() => _disposed = true;

  static int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  // ===========================================================================
  // Lifecycle
  // ===========================================================================

  /// Turns trigger-based change capture on or off in SQLite.
  Future<void> applyCaptureFlag() async {
    final db = await database();
    await db.update('sync_control', {
      'enabled': prefs.captureActive ? 1 : 0,
      'applying': 0,
    }, where: 'id = 0');
  }

  /// First enable (or re-enable) on this device: adopt the server's current
  /// wipe epoch so an old "delete everywhere" does not wipe fresh local data,
  /// then queue every local chat. Unchanged ones are skipped by hash later.
  Future<void> enable() => _serial(() async {
    final state = await remote.readState();
    prefs.knownWipeEpoch = state.wipeEpoch;
    await prefs.save(uid);
    await applyCaptureFlag();
    await _enqueueAllLocal();
  });

  /// Stops capture and drops queued work. Cloud data is untouched unless the
  /// caller also asks for [deleteCloudOnly].
  Future<void> disable() => _serial(() async {
    await applyCaptureFlag();
    final db = await database();
    await db.delete('sync_outbox');
    await db.delete('sync_inbox');
  });

  /// Media sync was just switched on: messages with attachments must be
  /// re-sent so their files are uploaded.
  Future<void> enqueueMessagesWithMedia() => _serial(() async {
    final db = await database();
    await db.rawInsert(
      '''
          INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          SELECT '${SyncSchema.kindMessage}', uuid, 'upsert', conversationId, ?
          FROM messages
          WHERE uuid IS NOT NULL AND uuid != ''
            AND photoPath IS NOT NULL AND length(photoPath) > 0
            AND EXISTS (SELECT 1 FROM conversations c
                            WHERE c.id = messages.conversationId
                              AND ($_mayUploadSql))
        ''',
      [_nowMs(), uid],
    );
  });

  Future<void> _enqueueAllLocal() async {
    final db = await database();
    final now = _nowMs();
    await db.transaction((txn) async {
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT '${SyncSchema.kindConversation}', id, 'upsert', id, ? FROM conversations
        WHERE $_mayUploadSql
      ''',
        [now, uid],
      );
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT '${SyncSchema.kindMessage}', uuid, 'upsert', conversationId, ?
        FROM messages WHERE uuid IS NOT NULL AND uuid != ''
          AND EXISTS (SELECT 1 FROM conversations c
                          WHERE c.id = messages.conversationId
                            AND ($_mayUploadSql))
      ''',
        [now, uid],
      );
      // Deletions that happened while capture was off.
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT kind, entityId, 'delete', entityId, ? FROM sync_state
        WHERE kind = '${SyncSchema.kindConversation}' AND deleted = 0
          AND entityId NOT IN (SELECT id FROM conversations)
      ''',
        [now],
      );
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT s.kind, s.entityId, 'delete', NULL, ? FROM sync_state s
        WHERE s.kind = '${SyncSchema.kindMessage}' AND s.deleted = 0
          AND s.entityId NOT IN (SELECT uuid FROM messages WHERE uuid IS NOT NULL)
      ''',
        [now],
      );
    });
  }

  /// Chats in the database whose owner is unknown.
  Future<int> unownedChatCount() async {
    final db = await database();
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM conversations WHERE ownerUid IS NULL',
          ),
        ) ??
        0;
  }

  Future<int> pendingCount() async {
    final db = await database();
    return Sqflite.firstIntValue(
          await db.rawQuery(prefs.syncMedia
              ? 'SELECT (SELECT COUNT(*) FROM sync_outbox) + '
                '(SELECT COUNT(DISTINCT sha256) FROM remote_media WHERE localPath IS NULL)'
              : 'SELECT COUNT(*) FROM sync_outbox'),
        ) ??
        0;
  }

  // ===========================================================================
  // Full sync run
  // ===========================================================================

  Future<SyncRunReport> run({bool manual = false}) => _serial(() async {
    final report = SyncRunReport();
    if (_disposed || !prefs.captureActive) return report;

    final state = await remote.readState();
    if (state.wipeEpoch > prefs.knownWipeEpoch) {
      // Another device chose "delete all history everywhere".
      await _wipeLocalChats();
      prefs.knownWipeEpoch = state.wipeEpoch;
      prefs.cursors.clear();
      await prefs.save(uid);
      onLocalDataChanged(const {}, reset: true);
    }

    report.pulled += await _pull(SyncRemote.conversations);
    report.pulled += await _pull(SyncRemote.messages);
    if (manual) {
      final db = await database();
      await db.update('sync_outbox', {
        'nextAttemptAt': 0,
      }, where: 'nextAttemptAt > 0');
    }
    await _push(report);
    final db = await database();
    final failures = await db.query(
      'sync_outbox',
      columns: ['kind'],
      where: 'attempts > 0 AND lastError IS NOT NULL',
      limit: 1,
    );
    if (prefs.syncMedia) {
      report.mediaDownloaded += await _downloadPendingMedia(limit: 40);
    }
    if (failures.isNotEmpty) throw StateError('Pending sync failures');
    prefs.lastSuccessAt = DateTime.now();
    await prefs.save(uid);
    debugPrint('[Sync] run complete: $report');
    return report;
  });

  // ===========================================================================
  // Pull
  // ===========================================================================

  Future<int> _pull(String collection) async {
    var cursor = prefs.cursors[collection];
    var applied = 0;
    while (!_disposed) {
      final page = await remote.pull(collection, cursor, limit: _pageSize);
      if (page.docs.isEmpty) break;
      final changes = _ChangeSet();
      final db = await database();
      await db.transaction((txn) async {
        await txn.update('sync_control', {'applying': 1}, where: 'id = 0');
        try {
          for (final doc in page.docs) {
            if (collection == SyncRemote.conversations) {
              await _applyConversation(txn, doc, changes);
            } else {
              await _applyMessage(txn, doc, changes);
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

  /// Applies changes that were parked while [conversationId] was on screen.
  Future<void> applyDeferred(String conversationId) => _serial(() async {
    final db = await database();
    final rows = await db.query(
      'sync_inbox',
      where: 'conversationId = ?',
      whereArgs: [conversationId],
    );
    if (rows.isEmpty) return;
    if (OpenConversationTracker.isOpen(conversationId)) return;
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
          if (item.kind == SyncSchema.kindConversation) {
            await _applyConversation(txn, item.doc, changes);
          } else {
            await _applyMessage(txn, item.doc, changes);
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
        'data': _stripServerFields(doc.data, keepDeviceId: true),
        't': doc.updatedAtMicros,
      }),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _applyConversation(
    Transaction txn,
    RemoteDoc doc,
    _ChangeSet changes,
  ) async {
    final id = doc.id;
    if (isFluxId(id) || await _blocked(txn, id)) return;
    final kind = SyncSchema.kindConversation;
    if (OpenConversationTracker.isOpen(id)) {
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

    final payload = _stripServerFields(doc.data);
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
    _ChangeSet changes,
  ) async {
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
    if (OpenConversationTracker.isOpen(convId)) {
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

    final payload = _stripServerFields(doc.data);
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

  // ===========================================================================
  // Push
  // ===========================================================================

  Future<void> _push(SyncRunReport report) async {
    final db = await database();
    for (var round = 0; round < 50 && !_disposed; round++) {
      final now = _nowMs();
      final due = await db.query(
        'sync_outbox',
        where: 'nextAttemptAt <= ?',
        whereArgs: [now],
        orderBy: 'enqueuedAt',
        limit: _pushBatch,
      );
      if (due.isEmpty) return;

      final prepared = <_Prepared>[];
      var mediaDelta = 0;
      for (final raw in due) {
        final entry = _OutboxEntry.fromRow(raw);
        try {
          final prep = await _prepare(db, entry, due, report);
          if (prep == null) continue; // postponed (chat still being written)
          mediaDelta += prep.mediaBytesAdded;
          prepared.add(prep);
        } on SyncPermanentError {
          rethrow;
        } catch (e) {
          await _backoff(db, [entry], e);
        }
      }
      if (prepared.isEmpty) {
        if (due.length < _pushBatch) return;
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
      if (due.length < _pushBatch) return;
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
    final rows = await db.query(
      'messages',
      where: 'uuid = ?',
      whereArgs: [entry.entityId],
      limit: 1,
    );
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

    final row = rows.first;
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
        _nowMs() - entry.enqueuedAt < _openChatSettle.inMilliseconds) {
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
        : (row['ts'] as num?)?.toInt() ?? _nowMs();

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
  static const _mayUploadSql = 'ownerUid = ?';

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
          'nextAttemptAt': _nowMs() + delayMs,
          'lastError': error.runtimeType.toString(),
        },
        where: 'kind = ? AND entityId = ? AND enqueuedAt = ?',
        whereArgs: [e.kind, e.entityId, e.enqueuedAt],
      );
    }
    await batch.commit(noResult: true);
  }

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
      'uploadedAt': _nowMs(),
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

  // ===========================================================================
  // Destructive actions
  // ===========================================================================

  /// Removes chats from this device only. Nothing is sent to the server;
  /// with sync on, the next run downloads the cloud copy again.
  Future<void> deleteLocalOnly() => _serial(() async {
    await _wipeLocalChats();
    prefs.cursors.clear();
    await prefs.save(uid);
    onLocalDataChanged(const {}, reset: true);
  });

  /// Removes the cloud copy only and turns sync off on this device.
  Future<void> deleteCloudOnly() => _serial(() async {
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
      await txn.update('media_blobs', {'uploadedAt': 0, 'remotePath': null});
    });
  });

  /// Deletes the whole history in the cloud and on every device.
  Future<void> deleteEverywhere() => _serial(() async {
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
    final files = <String>{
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
    final used = {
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

  // ===========================================================================
  // Bookkeeping helpers
  // ===========================================================================

  static Map<String, Object?> _stripServerFields(
    Map<String, Object?> data, {
    bool keepDeviceId = false,
  }) {
    final copy = Map<String, Object?>.from(data)
      ..remove('updatedAt')
      ..remove('purgeAt');
    if (!keepDeviceId) copy.remove('deviceId');
    // Anything else the server may add must stay JSON-encodable.
    copy.removeWhere((_, v) => v != null && !_isJsonValue(v));
    return copy;
  }

  static bool _isJsonValue(Object v) {
    if (v is String || v is num || v is bool) return true;
    if (v is List) return v.every((e) => e == null || _isJsonValue(e));
    if (v is Map) return v.values.every((e) => e == null || _isJsonValue(e));
    return false;
  }

  Future<_StateRow?> _state(DatabaseExecutor db, String kind, String id) async {
    final rows = await db.query(
      'sync_state',
      where: 'kind = ? AND entityId = ?',
      whereArgs: [kind, id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return _StateRow(
      hash: r['hash'] as String?,
      bytes: (r['bytes'] as num?)?.toInt() ?? 0,
      deleted: r['deleted'] == 1,
    );
  }

  Future<void> _setState(
    DatabaseExecutor db,
    String kind,
    String id, {
    required String? hash,
    required int bytes,
    required bool deleted,
  }) => db.insert('sync_state', {
    'kind': kind,
    'entityId': id,
    'hash': hash,
    'bytes': bytes,
    'deleted': deleted ? 1 : 0,
    'updatedAt': _nowMs(),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<_OutboxEntry?> _pending(
    DatabaseExecutor db,
    String kind,
    String id,
  ) async {
    final rows = await db.query(
      'sync_outbox',
      where: 'kind = ? AND entityId = ?',
      whereArgs: [kind, id],
      limit: 1,
    );
    return rows.isEmpty ? null : _OutboxEntry.fromRow(rows.first);
  }
}

class _ChangeSet {
  final Set<String> changed = {};
  final Set<String> touched = {};
  final List<String> filesToDelete = [];
  bool reset = false;
}

class _StateRow {
  const _StateRow({
    required this.hash,
    required this.bytes,
    required this.deleted,
  });
  final String? hash;
  final int bytes;
  final bool deleted;
}

class _OutboxEntry {
  const _OutboxEntry({
    required this.kind,
    required this.entityId,
    required this.op,
    required this.conversationId,
    required this.enqueuedAt,
    required this.attempts,
  });

  factory _OutboxEntry.fromRow(Map<String, Object?> r) => _OutboxEntry(
    kind: r['kind'] as String,
    entityId: r['entityId'] as String,
    op: r['op'] as String,
    conversationId: r['conversationId'] as String?,
    enqueuedAt: (r['enqueuedAt'] as num).toInt(),
    attempts: (r['attempts'] as num?)?.toInt() ?? 0,
  );

  final String kind;
  final String entityId;
  final String op;
  final String? conversationId;
  final int enqueuedAt;
  final int attempts;
}

class _Prepared {
  _Prepared(
    this.entry,
    this.write, {
    required this.hash,
    required this.bytes,
    required this.previousBytes,
    required this.deleted,
    this.mediaBytesAdded = 0,
    this.mediaFailure,
  });

  /// Nothing to send (unchanged, or never reached the server).
  _Prepared.drop(this.entry)
    : write = null,
      hash = null,
      bytes = 0,
      previousBytes = 0,
      deleted = false,
      mediaBytesAdded = 0,
      mediaFailure = null;

  final _OutboxEntry entry;
  final RemoteWrite? write;
  final String? hash;
  final int bytes;
  final int previousBytes;
  final bool deleted;
  final int mediaBytesAdded;
  final Object? mediaFailure;
}
