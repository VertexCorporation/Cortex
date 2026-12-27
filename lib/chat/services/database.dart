// lib/chat/services/database.dart

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../security/chat_vault.dart';
import '../../sync/schema.dart';

class DbHelper {
  static final DbHelper _i = DbHelper._internal();
  factory DbHelper() => _i;
  DbHelper._internal();

  Database? _db;
  Future<Database>? _openingDb;
  static const int _latestVersion = 16; // Define the latest version here

  // ---------------------------------------------------------------------------
  // Per-account isolation
  //
  // Every signed-in account gets its own database file, so switching accounts
  // on one device can never show the previous user's chats. The first account
  // that opens the app after this release adopts the legacy shared
  // `chat.sqlite` (it is the account that produced that history).
  // ---------------------------------------------------------------------------
  static const String _legacyFileName = 'chat.sqlite';
  static const String _legacyOwnerKey = 'chat_db_legacy_owner_v1';

  String? _accountId;
  String? _openingFor;
  String? _openedFor;
  bool _explicitlyBound = false;

  /// Until [bindAccount] is called (SyncController does it on every auth
  /// change), fall back to the signed-in Firebase user so an early read at
  /// startup still opens the right account's file.
  String? _resolveAccount() {
    if (_explicitlyBound) return _accountId;
    try {
      _accountId = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      _accountId = null; // Firebase not initialised (tests, early startup).
    }
    return _accountId;
  }

  /// The account the database is bound to (null = signed out, never the legacy file).
  String? get accountId => _accountId;

  /// Keep existing Firebase filenames and avoid lossy UID sanitization.
  static String fileNameFor(String? accountId) {
    if (accountId == null || accountId.isEmpty) return 'chat.signed-out.sqlite';
    if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(accountId)) {
      return 'chat_$accountId.sqlite';
    }
    return 'chat.custom.${sha256.convert(utf8.encode(accountId))}.sqlite';
  }

  /// Binds the helper to [accountId]. Closes the open database when the
  /// account changes; the next [db] access opens the new account's file.
  Future<void> bindAccount(String? accountId) async {
    if (_explicitlyBound &&
        _accountId == accountId &&
        (_db == null || _openedFor == accountId)) {
      return;
    }
    _accountId = accountId;
    _explicitlyBound = true;
    final opening = _openingDb;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {}
    }
    if (_db != null && _openedFor != accountId) {
      final old = _db!;
      _db = null;
      _openedFor = null;
      try {
        await old.close();
      } catch (e) {
        debugPrint('[Database] close on account switch failed: $e');
      }
    }
  }

  Future<Database> get db async {
    final requested = _resolveAccount();
    if (_db?.isOpen == true && _openedFor == requested) return _db!;
    while (_openingDb != null && _openingFor != requested) {
      final previous = _openingDb!;
      try {
        await previous;
      } catch (_) {
        // The previous account's open failure is unrelated to this account.
      }
      if (_resolveAccount() != requested) throw StateError('Database account changed');
      if (_db?.isOpen == true && _openedFor == requested) return _db!;
    }
    _openingFor = requested;
    final opening = _openingDb ??= _open().whenComplete(() {
      _openingDb = null;
    });
    final result = await opening;
    if (requested != _resolveAccount() ||
        _openedFor != requested ||
        !result.isOpen) {
      throw StateError('Database account changed');
    }
    return result;
  }

  Future<Database> _open() async {
    final target = _accountId;
    if (_db != null && _openedFor != target) {
      final stale = _db!;
      _db = null;
      try {
        await stale.close();
      } catch (_) {}
    }
    if (kIsWeb) {
      // Web: the ffi-web factory stores the database in IndexedDB. A bare
      // relative path is required there (path_provider is unavailable).
      // Never assign a shared browser history to an unknown account.
      final prefs = await SharedPreferences.getInstance();
      final known = target != null && target == prefs.getString(_legacyOwnerKey);
      _db = await openDatabase(
        known ? _legacyFileName : fileNameFor(target),
        version: _latestVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onOpen: _checkOwnerColumn,
      );
      _openedFor = target;
      return _db!;
    }
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, fileNameFor(target));
    if (target != null && target.isNotEmpty) {
      await _adoptLegacyDatabase(dir.path, path, target);
    }
    final openLocal = Platform.isAndroid || Platform.isIOS ? ChatVault.open : openDatabase;
    _db = await openLocal(
      path,
      version: _latestVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _checkOwnerColumn,
    );
    _openedFor = target;
    return _db!;
  }

  // A release may already report version 16 despite a partial upgrade.
  // Repair columns and capture objects in place. Never claim legacy rows.
  Future<void> _checkOwnerColumn(Database db) async {
    const conversationFields = {
      'modelTitle': "TEXT DEFAULT ''", 'modelImagePath': "TEXT DEFAULT ''",
      'isStarred': 'INTEGER DEFAULT 0', 'starredDate': 'INTEGER DEFAULT 0',
      'lastMessageDate': 'INTEGER DEFAULT 0', 'isArchived': 'INTEGER DEFAULT 0',
    };
    const messageFields = {
      'uuid': 'TEXT', 'ts': 'INTEGER', 'webSearchSources': 'TEXT',
      'toolSteps': 'TEXT', 'flowParticipant': 'TEXT',
      'isIncomplete': 'INTEGER DEFAULT 0', 'isError': 'INTEGER DEFAULT 0',
      'errorCode': 'TEXT', 'inputMode': 'TEXT', 'retryPlugins': 'TEXT',
    };
    Future<Set<String>> fields(String table) async => {
      for (final c in await db.rawQuery('PRAGMA table_info($table)')) c['name'] as String,
    };
    final chats = await fields('conversations');
    final messages = await fields('messages');
    final objects = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type IN ('table','trigger')",
    );
    final names = objects.map((r) => r['name']).toSet();
    if (chats.containsAll([...conversationFields.keys, 'ownerUid', 'createdAt', 'updatedAt']) &&
        messages.containsAll(messageFields.keys) &&
        names.containsAll(const ['sync_control', 'sync_outbox', 'sync_inbox',
          'sync_state', 'media_blobs', 'remote_media', 'message_meta',
          'trg_message_meta_ins', 'trg_message_meta_conv_del',
          'trg_sync_conv_ins', 'trg_sync_conv_upd', 'trg_sync_conv_del',
          'trg_sync_msg_ins', 'trg_sync_msg_upd', 'trg_sync_msg_del'])) {
      return;
    }
    await db.transaction((txn) async {
      for (final field in conversationFields.entries) {
        if (!chats.contains(field.key)) {
          await txn.execute('ALTER TABLE conversations ADD COLUMN ${field.key} ${field.value}');
        }
      }
      for (final field in messageFields.entries) {
        if (!messages.contains(field.key)) {
          await txn.execute('ALTER TABLE messages ADD COLUMN ${field.key} ${field.value}');
        }
      }
      await _migrateTo15(txn);
    });
  }

  /// Moves the pre-sync shared database to the first account that signs in,
  /// exactly once. Later accounts start with an empty database.
  Future<void> _adoptLegacyDatabase(
    String dir,
    String accountPath,
    String accountId,
  ) async {
    try {
      final legacy = File(join(dir, _legacyFileName));
      if (!await legacy.exists() || await File(accountPath).exists()) return;
      final prefs = await SharedPreferences.getInstance();
      final owner = prefs.getString(_legacyOwnerKey);
      if (owner != null && owner != accountId) return;
      await prefs.setString(_legacyOwnerKey, accountId);
      for (final suffix in const ['', '-wal', '-shm', '-journal']) {
        final f = File('${legacy.path}$suffix');
        if (await f.exists()) await f.rename('$accountPath$suffix');
      }
      debugPrint('[Database] Legacy chat history adopted by the signed-in account.');
    } catch (e) {
      // Never block startup: worst case the account starts empty and the
      // legacy file stays where it is for a later attempt.
      debugPrint('[Database] Legacy adoption skipped: $e');
    }
  }

  /// Size in bytes of the bound account's database files (db + journals).
  Future<int> fileSizeBytes() async {
    if (kIsWeb) return 0;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final base = join(dir.path, fileNameFor(_accountId));
      var total = 0;
      for (final suffix in const ['', '-wal', '-shm', '-journal']) {
        final f = File('$base$suffix');
        if (await f.exists()) total += await f.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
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
        ownerUid        TEXT,
        ${SyncSchema.conversationColumnsV14}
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
        retryPlugins      TEXT,
        flowParticipant   TEXT
      );
    ''');
    await d.execute('''
      CREATE UNIQUE INDEX messages_conv_idx
      ON messages(conversationId, idx);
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
    for (final statement in _ownerIndexStatements) {
      await d.execute(statement);
    }
    for (final statement in SyncSchema.createStatements()) {
      await d.execute(statement);
    }
  }

  static const List<String> _ownerIndexStatements = [
    'CREATE INDEX IF NOT EXISTS idx_messages_ts ON messages(ts DESC);',
    '''
      CREATE INDEX IF NOT EXISTS idx_conversations_owner
      ON conversations(ownerUid);
    ''',
  ];

  /// Brings any database at v13 or v14 to the v15 schema.
  ///
  /// Two different schemas were built as version 14: one added
  /// `conversations.ownerUid`, the other the sync tables. The version number
  /// therefore says nothing about which parts exist, so each part is checked.
  /// Existing chats without an owner keep a NULL `ownerUid`: nothing in the
  /// database says which account wrote them.
  Future<void> _migrateTo15(DatabaseExecutor d) async {
    final info = await d.rawQuery('PRAGMA table_info(conversations)');
    final columns = {for (final column in info) column['name'] as String};
    if (!columns.contains('ownerUid')) {
      await d.execute('ALTER TABLE conversations ADD COLUMN ownerUid TEXT;');
    }
    for (final statement in _ownerIndexStatements) {
      await d.execute(statement);
    }
    final metaTable = await d.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'message_meta'",
    );
    // Cloud sync stays OFF for every user who has not enabled it.
    for (final statement in SyncSchema.migrationStatements(
      conversationColumns: columns,
      hasSyncTables: metaTable.isNotEmpty,
    )) {
      await d.execute(statement);
    }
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
        // 14 is handled by _migrateTo15: two different schemas used it.
      }
    }
    await batch.commit();
    // Not batched: it has to read the current schema first. sqflite runs
    // onUpgrade in one transaction, so a failure rolls everything back.
    if (oldV < 15) await _migrateTo15(d);
    if (oldV < 16) {
      final info = await d.rawQuery("PRAGMA table_info(messages)");
      final names = info.map((column) => column["name"]).toSet();
      for (final field in const {"isError": "INTEGER DEFAULT 0", "errorCode": "TEXT", "inputMode": "TEXT", "retryPlugins": "TEXT"}.entries) {
        if (!names.contains(field.key)) {
          await d.execute("ALTER TABLE messages ADD COLUMN ${field.key} ${field.value}");
        }
      }
    }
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


