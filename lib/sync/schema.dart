// lib/sync/schema.dart
//
// SQLite schema used by cloud sync (part of database version 15).
//
// Change capture is done with SQLite triggers instead of editing every write
// path in ChatStorageService: any INSERT/UPDATE/DELETE on `conversations` or
// `messages` enqueues a coalesced row in `sync_outbox` — but only while sync is
// enabled and while the engine is not itself applying remote changes
// (`sync_control.applying`), so remote writes are never echoed back.
//
// `message_meta` gives every message a stable, device-independent ordering
// key (`createdAt`). It is maintained for all users (sync on or off) because
// `saveCurrentMessages` deletes and re-inserts whole conversations; the meta
// row survives that and keeps the original creation time.

class SyncSchema {
  const SyncSchema._();

  /// Kinds used in `sync_outbox` / `sync_state`.
  static const String kindConversation = 'c';
  static const String kindMessage = 'm';

  // Millisecond wall clock inside SQLite (strftime('%s') is only seconds).
  static const String _nowMs =
      "CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)";
  static const String _active =
      '(SELECT enabled = 1 AND applying = 0 FROM sync_control WHERE id = 0)';

  /// Statements creating the sync tables, indexes and triggers. Safe to run on
  /// a fresh database (after the v13 tables exist) and on one that already has them.
  static List<String> createStatements() => [
        // ---- control row read by every trigger ----
        '''
        CREATE TABLE IF NOT EXISTS sync_control (
          id        INTEGER PRIMARY KEY CHECK (id = 0),
          enabled   INTEGER NOT NULL DEFAULT 0,
          applying  INTEGER NOT NULL DEFAULT 0
        );
        ''',
        'INSERT OR IGNORE INTO sync_control (id, enabled, applying) VALUES (0, 0, 0);',

        // ---- durable, coalesced queue of local changes ----
        '''
        CREATE TABLE IF NOT EXISTS sync_outbox (
          kind            TEXT NOT NULL,
          entityId        TEXT NOT NULL,
          op              TEXT NOT NULL,
          conversationId  TEXT,
          enqueuedAt      INTEGER NOT NULL,
          attempts        INTEGER NOT NULL DEFAULT 0,
          nextAttemptAt   INTEGER NOT NULL DEFAULT 0,
          lastError       TEXT,
          PRIMARY KEY (kind, entityId)
        );
        ''',
        'CREATE INDEX IF NOT EXISTS idx_sync_outbox_due ON sync_outbox(nextAttemptAt);',

        // ---- last state this device agreed on with the server ----
        '''
        CREATE TABLE IF NOT EXISTS sync_state (
          kind       TEXT NOT NULL,
          entityId   TEXT NOT NULL,
          hash       TEXT,
          bytes      INTEGER NOT NULL DEFAULT 0,
          deleted    INTEGER NOT NULL DEFAULT 0,
          updatedAt  INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY (kind, entityId)
        );
        ''',

        // ---- remote changes deferred because their chat is open on screen ----
        '''
        CREATE TABLE IF NOT EXISTS sync_inbox (
          kind            TEXT NOT NULL,
          entityId        TEXT NOT NULL,
          conversationId  TEXT NOT NULL,
          payload         TEXT NOT NULL,
          PRIMARY KEY (kind, entityId)
        );
        ''',
        'CREATE INDEX IF NOT EXISTS idx_sync_inbox_conv ON sync_inbox(conversationId);',

        // ---- content-addressed media already uploaded from this device ----
        '''
        CREATE TABLE IF NOT EXISTS media_blobs (
          localPath   TEXT PRIMARY KEY,
          sha256      TEXT NOT NULL,
          sizeBytes   INTEGER NOT NULL DEFAULT 0,
          modifiedMs  INTEGER NOT NULL DEFAULT 0,
          remotePath  TEXT,
          uploadedAt  INTEGER NOT NULL DEFAULT 0
        );
        ''',
        'CREATE INDEX IF NOT EXISTS idx_media_blobs_sha ON media_blobs(sha256);',

        // ---- media referenced by remote messages, downloaded lazily ----
        '''
        CREATE TABLE IF NOT EXISTS remote_media (
          messageUuid  TEXT NOT NULL,
          sha256       TEXT NOT NULL,
          remotePath   TEXT NOT NULL,
          mime         TEXT,
          sizeBytes    INTEGER NOT NULL DEFAULT 0,
          localPath    TEXT,
          PRIMARY KEY (messageUuid, sha256)
        );
        ''',

        // ---- stable message ordering across devices ----
        '''
        CREATE TABLE IF NOT EXISTS message_meta (
          uuid            TEXT PRIMARY KEY,
          conversationId  TEXT,
          createdAt       INTEGER NOT NULL
        );
        ''',
        'CREATE INDEX IF NOT EXISTS idx_message_meta_conv ON message_meta(conversationId);',
        'CREATE INDEX IF NOT EXISTS idx_messages_uuid ON messages(uuid);',

        // New messages are always ordered after everything this device has
        // already seen in the chat, even when several are inserted in one
        // batch with the same wall-clock `ts`.
        '''
        CREATE TRIGGER IF NOT EXISTS trg_message_meta_ins
        AFTER INSERT ON messages
        WHEN NEW.uuid IS NOT NULL AND NEW.uuid != ''
        BEGIN
          INSERT OR IGNORE INTO message_meta (uuid, conversationId, createdAt)
          VALUES (
            NEW.uuid,
            NEW.conversationId,
            MAX(
              COALESCE(NEW.ts, $_nowMs),
              COALESCE((SELECT MAX(createdAt) FROM message_meta
                        WHERE conversationId = NEW.conversationId), 0) + 1
            )
          );
        END;
        ''',
        '''
        CREATE TRIGGER IF NOT EXISTS trg_message_meta_conv_del
        AFTER DELETE ON conversations
        BEGIN
          DELETE FROM message_meta WHERE conversationId = OLD.id;
        END;
        ''',

        // ---- change capture: conversations ----
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_conv_ins
        AFTER INSERT ON conversations WHEN $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindConversation', NEW.id, 'upsert', NEW.id, $_nowMs);
        END;
        ''',
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_conv_upd
        AFTER UPDATE ON conversations WHEN $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindConversation', NEW.id, 'upsert', NEW.id, $_nowMs);
        END;
        ''',
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_conv_del
        AFTER DELETE ON conversations WHEN $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindConversation', OLD.id, 'delete', OLD.id, $_nowMs);
        END;
        ''',

        // ---- change capture: messages (keyed by the device-independent uuid) ----
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_msg_ins
        AFTER INSERT ON messages
        WHEN NEW.uuid IS NOT NULL AND NEW.uuid != '' AND $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindMessage', NEW.uuid, 'upsert', NEW.conversationId, $_nowMs);
        END;
        ''',
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_msg_upd
        AFTER UPDATE ON messages
        WHEN NEW.uuid IS NOT NULL AND NEW.uuid != '' AND $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindMessage', NEW.uuid, 'upsert', NEW.conversationId, $_nowMs);
        END;
        ''',
        '''
        CREATE TRIGGER IF NOT EXISTS trg_sync_msg_del
        AFTER DELETE ON messages
        WHEN OLD.uuid IS NOT NULL AND OLD.uuid != '' AND $_active
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (kind, entityId, op, conversationId, enqueuedAt)
          VALUES ('$kindMessage', OLD.uuid, 'delete', OLD.conversationId, $_nowMs);
        END;
        ''',
      ];

  /// Adds whatever part of the sync schema a v13/v14 database lacks.
  ///
  /// Rows are only back-filled when the matching part is new. A database that
  /// already has the sync tables may have capture on, and touching its rows
  /// would queue every chat for upload again. Without them the back-fill runs
  /// before [createStatements], so there are no triggers to fire.
  static List<String> migrationStatements({
    required Set<String> conversationColumns,
    required bool hasSyncTables,
  }) => [
        for (final column in const ['createdAt', 'updatedAt'])
          if (!conversationColumns.contains(column)) ...[
            'ALTER TABLE conversations ADD COLUMN $column INTEGER DEFAULT 0;',
            if (!hasSyncTables)
              'UPDATE conversations SET $column = COALESCE(lastMessageDate, 0);',
          ],
        if (!hasSyncTables)
          // Legacy rows written before v4 have no uuid; give them one so they
          // can be addressed across devices.
          "UPDATE messages SET uuid = lower(hex(randomblob(16))) WHERE uuid IS NULL OR uuid = '';",
        ...createStatements(),
        // Seed ordering keys from the current local order: the earliest `ts`
        // of the chat plus the message position keeps the visible order.
        if (!hasSyncTables)
          '''
        INSERT OR IGNORE INTO message_meta (uuid, conversationId, createdAt)
        SELECT m.uuid, m.conversationId,
               COALESCE((SELECT MIN(m2.ts) FROM messages m2
                         WHERE m2.conversationId = m.conversationId), 0) + m.idx
        FROM messages m
        WHERE m.uuid IS NOT NULL AND m.uuid != '';
        ''',
      ];

  /// Columns sync added to `conversations`, for the fresh-install schema.
  static const String conversationColumnsV14 =
      'createdAt INTEGER DEFAULT 0, updatedAt INTEGER DEFAULT 0';
}
