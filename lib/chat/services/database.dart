// lib/chat/services/database.dart

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DbHelper {
  static final DbHelper _i = DbHelper._internal();
  factory DbHelper() => _i;
  DbHelper._internal();

  Database? _db;
  Future<Database>? _openingDb;
  static const int _latestVersion = 15; // Define the latest version here

  Future<Database> get db async {
    if (_db != null) return _db!;
    return _openingDb ??= _open().whenComplete(() {
      _openingDb = null;
    });
  }

  Future<Database> _open() async {
    if (kIsWeb) {
      // Web: the ffi-web factory stores the database in IndexedDB. A bare
      // relative path is required there (path_provider is unavailable).
      _db = await openDatabase(
        'chat.sqlite',
        version: _latestVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
      return _db!;
    }
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'chat.sqlite');
    _db = await openDatabase(
      path,
      version: _latestVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  // This function is called ONLY when the database is created for the very first time.
  // It should contain the schema for the LATEST version.
  Future<void> _onCreate(Database d, int v) async {
    debugPrint("[Database] onCreate: Creating new database with version $v");
    await d.execute('''
      CREATE TABLE conversations (
        id              TEXT PRIMARY KEY,
        title           TEXT,
        modelId         TEXT,
        modelTitle      TEXT DEFAULT '',
        modelImagePath  TEXT DEFAULT '',
        isStarred       INTEGER DEFAULT 0,
        starredDate     INTEGER DEFAULT 0,
        lastMessageDate INTEGER DEFAULT 0,
        isArchived      INTEGER DEFAULT 0,
        ownerUid        TEXT
      );
    ''');
    await d.execute('''
      CREATE TABLE messages (
        id                INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid              TEXT,
        conversationId    TEXT,
        idx               INTEGER,
        text              TEXT,
        isUser            INTEGER,
        photoPath         TEXT,
        isReported        INTEGER,
        model             TEXT,
        includeInContext  INTEGER,
        ts                INTEGER,
        webSearchSources  TEXT,
        toolSteps         TEXT,
        isIncomplete      INTEGER DEFAULT 0,
        isError           INTEGER DEFAULT 0,
        errorCode         TEXT,
        inputMode         TEXT,
        flowParticipant   TEXT
      );
    ''');
    await d.execute('''
      CREATE UNIQUE INDEX messages_conv_idx
      ON messages(conversationId, idx);
    ''');
    await d.execute('''
      CREATE INDEX idx_messages_ts
      ON messages(ts DESC);
    ''');
    await d.execute('''
      CREATE INDEX idx_conversations_owner
      ON conversations(ownerUid);
    ''');
    await d.execute('''
      CREATE TABLE recent_models (
        model_id    TEXT PRIMARY KEY,
        last_used   INTEGER
      );
    ''');
    await d.execute('''
 CREATE TABLE semantic_memories (
 id INTEGER PRIMARY KEY AUTOINCREMENT,
 category TEXT,
 key_phrase TEXT UNIQUE,
 content TEXT,
 created_at INTEGER,
 importance INTEGER DEFAULT 3
 );
 ''');
    await d.execute('''
      CREATE TABLE rag_documents (
        id          TEXT PRIMARY KEY,
        title       TEXT,
        filePath    TEXT,
        sizeBytes   INTEGER DEFAULT 0,
        mimeType    TEXT DEFAULT '',
        status      TEXT DEFAULT 'pending',
        chunkCount  INTEGER DEFAULT 0,
        createdAt   INTEGER DEFAULT 0,
        updatedAt   INTEGER DEFAULT 0
      );
    ''');
    await d.execute('''
      CREATE TABLE rag_chunks (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        documentId  TEXT,
        chunkIndex  INTEGER,
        text        TEXT,
        charStart   INTEGER DEFAULT 0,
        charEnd     INTEGER DEFAULT 0
      );
    ''');
    await d.execute('''
      CREATE INDEX IF NOT EXISTS idx_rag_chunks_doc
      ON rag_chunks(documentId);
    ''');
  }

  // This function is called when a user with an OLDER database version opens the app.
  // It applies all necessary changes step-by-step.
  Future<void> _onUpgrade(Database d, int oldV, int newV) async {
    debugPrint("[Database] onUpgrade: Upgrading from version $oldV to $newV");
    var batch = d.batch();

    for (var i = oldV; i < newV; i++) {
      debugPrint("[Database] Applying migration for version ${i + 1}");
      switch (i + 1) {
        case 2:
          batch.execute(
            'ALTER TABLE conversations ADD COLUMN isStarred INTEGER DEFAULT 0;',
          );
          batch.execute('''
            CREATE UNIQUE INDEX IF NOT EXISTS messages_conv_idx
            ON messages(conversationId, idx);
          ''');
          break;
        case 3:
          batch.execute(
            'ALTER TABLE conversations ADD COLUMN lastMessageDate INTEGER DEFAULT 0;',
          );
          break;
        case 4:
          batch.execute('ALTER TABLE messages ADD COLUMN uuid TEXT;');
          break;
        case 5:
          batch.execute('''
            CREATE TABLE recent_models (
              model_id    TEXT PRIMARY KEY,
              last_used   INTEGER
            );
          ''');
          break;
        case 6:
          batch.execute(
            'ALTER TABLE conversations ADD COLUMN starredDate INTEGER DEFAULT 0;',
          );
          break;
        case 7:
          batch.execute(
            'ALTER TABLE messages ADD COLUMN webSearchSources TEXT;',
          );
          break;
        case 8:
          batch.execute(
            "ALTER TABLE conversations ADD COLUMN modelTitle TEXT DEFAULT '';",
          );
          batch.execute(
            "ALTER TABLE conversations ADD COLUMN modelImagePath TEXT DEFAULT '';",
          );
          break;
        case 9:
          batch.execute('''
 CREATE TABLE semantic_memories (
 id INTEGER PRIMARY KEY AUTOINCREMENT,
 category TEXT,
 key_phrase TEXT UNIQUE,
 content TEXT,
 created_at INTEGER,
 importance INTEGER DEFAULT 3
 );
 ''');
          break;
        case 10:
          batch.execute(
            "ALTER TABLE conversations ADD COLUMN isArchived INTEGER DEFAULT 0;",
          );
          break;
        case 11:
          batch.execute('''
            CREATE TABLE rag_documents (
              id          TEXT PRIMARY KEY,
              title       TEXT,
              filePath    TEXT,
              sizeBytes   INTEGER DEFAULT 0,
              mimeType    TEXT DEFAULT '',
              status      TEXT DEFAULT 'pending',
              chunkCount  INTEGER DEFAULT 0,
              createdAt   INTEGER DEFAULT 0,
              updatedAt   INTEGER DEFAULT 0
            );
          ''');
          batch.execute('''
            CREATE TABLE rag_chunks (
              id          INTEGER PRIMARY KEY AUTOINCREMENT,
              documentId  TEXT,
              chunkIndex  INTEGER,
              text        TEXT,
              charStart   INTEGER DEFAULT 0,
              charEnd     INTEGER DEFAULT 0
            );
          ''');
          batch.execute('''
            CREATE INDEX IF NOT EXISTS idx_rag_chunks_doc
            ON rag_chunks(documentId);
          ''');
          break;
        case 12:
          // Explicit completion contract + durable tool-step trace:
          // - toolSteps: JSON string array of executed tool names so the
          //   tile can render the tool trace after a chat is reopened.
          // - isIncomplete: the server-reported truncation marker so a
          //   cut-short response is never mistaken for a complete one.
          batch.execute('ALTER TABLE messages ADD COLUMN toolSteps TEXT;');
          batch.execute(
            'ALTER TABLE messages ADD COLUMN isIncomplete INTEGER DEFAULT 0;',
          );
          break;
        case 13:
          batch.execute(
            'ALTER TABLE messages ADD COLUMN flowParticipant TEXT;',
          );
          break;
        case 14:
          batch.execute('ALTER TABLE conversations ADD COLUMN ownerUid TEXT;');
          batch.execute('''
            CREATE INDEX IF NOT EXISTS idx_messages_ts
            ON messages(ts DESC);
          ''');
          batch.execute('''
            CREATE INDEX IF NOT EXISTS idx_conversations_owner
            ON conversations(ownerUid);
          ''');
          break;
        case 15:
          batch.execute('ALTER TABLE messages ADD COLUMN isError INTEGER DEFAULT 0;');
          batch.execute('ALTER TABLE messages ADD COLUMN errorCode TEXT;');
          batch.execute('ALTER TABLE messages ADD COLUMN inputMode TEXT;');
          break;
      }
    }
    await batch.commit();
    debugPrint("[Database] onUpgrade: All migrations successfully applied.");
  }

  /// Compresses the database and cleans up unused space (Disk Saver).
  /// Call this method occasionally (e.g., after heavy deletions or sync).
  Future<void> optimizeDatabase() async {
    try {
      // Ensure the database is initialized
      if (_db == null) await db;

      await _db!.execute('VACUUM');
      debugPrint(
        "[DatabaseHelper] Database vacuumed and optimized (Disk Space Reclaimed).",
      );
    } catch (e) {
      debugPrint(
        "[DatabaseHelper] Optimization failed (likely disk full or locked): $e",
      );
    }
  }
}
