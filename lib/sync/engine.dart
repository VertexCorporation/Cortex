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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/space/source.dart';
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

part 'engine/pull.dart';
part 'engine/push.dart';
part 'engine/media.dart';
part 'engine/cleanup.dart';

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
  bool pending = false;

  @override
  String toString() =>
      'pulled=$pulled pushed=$pushed skipped=$skippedUnchanged '
      'mediaUp=$mediaUploaded mediaDown=$mediaDownloaded';
}

class SyncCancelled implements Exception {}

class SyncEngine {
  int _generation = 0;
  int? _running;
  void cancelRun() => _generation++;
  void _checkpoint() {
    _checkActive();
    if (_running != null && _running != _generation) throw SyncCancelled();
  }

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

  Future<void> _enqueueAllLocal({bool recoverMissing = false}) async {
    final db = await database();
    final now = _nowMs();
    await db.transaction((txn) async {
      // Older assistant placeholders sometimes reached SQLite without an ID.
      await txn.rawUpdate("""
        UPDATE messages SET uuid = lower(hex(randomblob(16)))
        WHERE (uuid IS NULL OR uuid = '') AND conversationId IN
          (SELECT id FROM conversations WHERE $_mayUploadSql)
      """, [uid]);
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT '${SyncSchema.kindConversation}', id, 'upsert', id, ? FROM conversations
        WHERE $_mayUploadSql
          AND (? = 0 OR (NOT EXISTS (SELECT 1 FROM sync_state s
            WHERE s.kind = '${SyncSchema.kindConversation}' AND s.entityId = conversations.id)
            AND NOT EXISTS (SELECT 1 FROM sync_inbox i WHERE i.conversationId = conversations.id)))
      ''',
        [now, uid, recoverMissing ? 1 : 0],
      );
      await txn.rawInsert(
        '''
        INSERT OR IGNORE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
        SELECT '${SyncSchema.kindMessage}', uuid, 'upsert', conversationId, ?
        FROM messages WHERE uuid IS NOT NULL AND uuid != ''
          AND EXISTS (SELECT 1 FROM conversations c
                          WHERE c.id = messages.conversationId
                            AND ($_mayUploadSql))
          AND (? = 0 OR (NOT EXISTS (SELECT 1 FROM sync_state s
            WHERE s.kind = '${SyncSchema.kindMessage}' AND s.entityId = messages.uuid)
            AND NOT EXISTS (SELECT 1 FROM sync_inbox i WHERE i.conversationId = messages.conversationId)))
      ''',
        [now, uid, recoverMissing ? 1 : 0],
      );
      if (recoverMissing) return;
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

  Future<SyncRunReport> run({bool manual = false}) {
    final generation = _generation;
    return _serial(() async {
      _running = generation;
      try {
        _checkpoint();
        return await _run(manual);
      } finally {
        _running = null;
      }
    });
  }

  Future<SyncRunReport> _run(bool manual) async {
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
    _checkpoint();
    if (manual) {
      await applyCaptureFlag();
      await _enqueueAllLocal(recoverMissing: true);
      final db = await database();
      await db.update('sync_outbox', {
        'nextAttemptAt': 0,
      }, where: 'nextAttemptAt > 0');
    }
    _checkpoint();
    await _push(report);
    _checkpoint();
    final db = await database();
    final failures = await db.query(
      'sync_outbox',
      columns: ['kind'],
      where: 'attempts > 0 AND lastError IS NOT NULL',
      limit: 1,
    );
    if (prefs.syncMedia) {
      await _pushSpace(db, report);
      report.mediaDownloaded += await _downloadPendingMedia(limit: 40);
    }
    _checkpoint();
    if (failures.isNotEmpty) throw StateError('Pending sync failures');
    _checkActive();
    // A settling open message or a capped batch is pending, not a failure.
    // Do not report a new success timestamp until the queue is drained.
    if (await pendingCount() > 0) {
      report.pending = true;
      return report;
    }
    prefs.lastSuccessAt = DateTime.now();
    await prefs.save(uid);
    debugPrint('[Sync] run complete: $report');
    return report;
  }

  /// Applies changes that were parked while [conversationId] was on screen.
  Future<void> applyDeferred(String conversationId) =>
      _pullApplyDeferred(conversationId);

  Future<void> refreshOpenChat(String id, bool Function() stillIdle) =>
      _pullApplyDeferred(id, refreshGuard: stillIdle);

  static const _mayUploadSql = 'ownerUid = ?';

  // ===========================================================================
  // Destructive actions
  // ===========================================================================

  /// Removes chats from this device only. Nothing is sent to the server;
  /// with sync on, the next run downloads the cloud copy again.
  Future<void> deleteLocalOnly() => _mediaDeleteLocalOnly();

  /// Removes the cloud copy only and turns sync off on this device.
  Future<void> deleteCloudOnly() => _cleanupDeleteCloudOnly();

  /// Deletes the whole history in the cloud and on every device.
  Future<void> deleteEverywhere() => _cleanupDeleteEverywhere();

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
