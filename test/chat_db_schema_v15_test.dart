// Two released schemas both called themselves version 14: the "owner" one
// (conversations.ownerUid) and the "sync" one (sync_* tables). Every starting
// point must end in the same version 16 schema without losing user data.

import 'dart:io';

import 'package:cortex/chat/services/database.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/sync/schema.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ---- Copies of historical schemas. Do not update them with the app. ----

const _conversationsV13 = '''
  id TEXT PRIMARY KEY, title TEXT, modelId TEXT,
  modelTitle TEXT DEFAULT '', modelImagePath TEXT DEFAULT '',
  isStarred INTEGER DEFAULT 0, starredDate INTEGER DEFAULT 0,
  lastMessageDate INTEGER DEFAULT 0, isArchived INTEGER DEFAULT 0''';

const _restOfV13 = [
  '''CREATE TABLE messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT, conversationId TEXT,
    idx INTEGER, text TEXT, isUser INTEGER, photoPath TEXT,
    isReported INTEGER, model TEXT, includeInContext INTEGER, ts INTEGER,
    webSearchSources TEXT, toolSteps TEXT, isIncomplete INTEGER DEFAULT 0,
    flowParticipant TEXT)''',
  'CREATE UNIQUE INDEX messages_conv_idx ON messages(conversationId, idx)',
  'CREATE TABLE recent_models (model_id TEXT PRIMARY KEY, last_used INTEGER)',
  '''CREATE TABLE semantic_memories (
    id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT,
    key_phrase TEXT UNIQUE, content TEXT, created_at INTEGER,
    importance INTEGER DEFAULT 3)''',
  '''CREATE TABLE rag_documents (
    id TEXT PRIMARY KEY, title TEXT, filePath TEXT,
    sizeBytes INTEGER DEFAULT 0, mimeType TEXT DEFAULT '',
    status TEXT DEFAULT 'pending', chunkCount INTEGER DEFAULT 0,
    createdAt INTEGER DEFAULT 0, updatedAt INTEGER DEFAULT 0)''',
  '''CREATE TABLE rag_chunks (
    id INTEGER PRIMARY KEY AUTOINCREMENT, documentId TEXT,
    chunkIndex INTEGER, text TEXT, charStart INTEGER DEFAULT 0,
    charEnd INTEGER DEFAULT 0)''',
  'CREATE INDEX idx_rag_chunks_doc ON rag_chunks(documentId)',
];

Future<void> _createV1(Database d) async {
  await d.execute('''CREATE TABLE conversations (
    id TEXT PRIMARY KEY, title TEXT, modelId TEXT)''');
  await d.execute('''CREATE TABLE messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT, conversationId TEXT, idx INTEGER,
    text TEXT, isUser INTEGER, photoPath TEXT, isReported INTEGER,
    model TEXT, includeInContext INTEGER, ts INTEGER)''');
}

Future<void> _createV13(Database d) async {
  await d.execute('CREATE TABLE conversations ($_conversationsV13)');
  for (final statement in _restOfV13) {
    await d.execute(statement);
  }
}

Future<void> _createOwnerV14(Database d) async {
  await d.execute(
    'CREATE TABLE conversations ($_conversationsV13, ownerUid TEXT)',
  );
  for (final statement in _restOfV13) {
    await d.execute(statement);
  }
  await d.execute('CREATE INDEX idx_messages_ts ON messages(ts DESC)');
  await d.execute(
    'CREATE INDEX idx_conversations_owner ON conversations(ownerUid)',
  );
}

Future<void> _createSyncV14(Database d) async {
  await d.execute('''CREATE TABLE conversations ($_conversationsV13,
    createdAt INTEGER DEFAULT 0, updatedAt INTEGER DEFAULT 0)''');
  for (final statement in _restOfV13) {
    await d.execute(statement);
  }
  for (final statement in SyncSchema.createStatements()) {
    await d.execute(statement);
  }
}

/// table name -> sorted "column type default pk" list, plus every index and
/// trigger. Column order is left out: ALTER TABLE can only append.
Future<Map<String, List<String>>> _schemaOf(Database db) async {
  final result = <String, List<String>>{};
  final objects = await db.rawQuery(
    "SELECT type, name, tbl_name FROM sqlite_master "
    "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
  );
  for (final object in objects) {
    final name = object['name'] as String;
    if (object['type'] == 'table') {
      final columns = await db.rawQuery('PRAGMA table_info($name)');
      result['table $name'] = [
        for (final c in columns)
          '${c['name']} ${c['type']} ${c['dflt_value']} ${c['pk']}',
      ]..sort();
    } else if (object['type'] == 'index') {
      final columns = await db.rawQuery('PRAGMA index_info($name)');
      result['index $name'] = [
        '${object['tbl_name']}',
        for (final c in columns) '${c['name']}',
      ];
    } else {
      result['${object['type']} $name'] = ['${object['tbl_name']}'];
    }
  }
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('cortex_schema_v15');
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);
  });

  tearDown(() async {
    await DbHelper().bindAccount('closed');
    messenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  /// Writes [account]'s database file as an older app version left it.
  Future<void> seed(
    String account,
    int version,
    Future<void> Function(Database) create,
    Future<void> Function(Database) fill,
  ) async {
    final db = await databaseFactoryFfi.openDatabase(
      p.join(root.path, account.isEmpty ? 'chat.sqlite' : DbHelper.fileNameFor(account)),
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (d, _) => create(d),
      ),
    );
    await fill(db);
    await db.close();
  }

  Future<Database> open(String account) async {
    await DbHelper().bindAccount(account);
    return DbHelper().db;
  }

  Future<void> fillChat(
    Database d, {
    Map<String, Object?> conversation = const {},
    bool uuids = true,
  }) async {
    await d.insert('conversations', {
      'id': 'old',
      'title': 'Old chat',
      'modelId': 'm',
      ...conversation,
    });
    for (var i = 0; i < 2; i++) {
      await d.insert('messages', {
        if (uuids) 'uuid': 'u$i',
        'conversationId': 'old',
        'idx': i,
        'text': 'text $i',
        'isUser': 1 - i,
        'ts': 1000 + i,
      });
    }
  }

  Future<void> expectUsable(Database db) async {
    expect(await db.getVersion(), 16);
    expect(
      await ChatStorageService.saveConversation('new', 'New one', const []),
      'New one',
    );
    final rows = await db.query('conversations', where: "id = 'new'");
    expect(rows.single['title'], 'New one');
  }

  Future<void> expectChatKept(Database db) async {
    final chat = await db.query('conversations', where: "id = 'old'");
    expect(chat.single['title'], 'Old chat');
    final messages = await db.query('messages', orderBy: 'idx');
    expect(messages.map((m) => m['text']), ['text 0', 'text 1']);
    expect(messages.map((m) => m['ts']), [1000, 1001]);
    final meta = await db.rawQuery('''
      SELECT m.idx FROM messages m JOIN message_meta mm ON mm.uuid = m.uuid
      ORDER BY mm.createdAt''');
    expect(meta.map((m) => m['idx']), [0, 1]);
  }

  test('fresh install has the owner and sync schema and saves a chat', () async {
    final db = await open('fresh');
    final schema = await _schemaOf(db);
    expect(
      schema.keys,
      containsAll([
        'index idx_conversations_owner',
        'index idx_messages_ts',
        'table sync_control',
        'table sync_outbox',
        'table sync_state',
        'table sync_inbox',
        'table media_blobs',
        'table remote_media',
        'table message_meta',
        'trigger trg_sync_msg_ins',
      ]),
    );
    expect(
      schema['table conversations'],
      containsAll([
        'ownerUid TEXT null 0',
        'createdAt INTEGER 0 0',
        'updatedAt INTEGER 0 0',
      ]),
    );
    await expectUsable(db);
  });

  test('a version 16 database missing ownerUid can save new chats', () async {
    final db = await open('partial');
    await fillChat(db);
    await db.execute('DROP INDEX idx_conversations_owner');
    await db.execute('ALTER TABLE conversations DROP COLUMN ownerUid');
    await DbHelper().bindAccount(null);
    final repaired = await open('partial');
    expect((await repaired.query('conversations')).single['ownerUid'], isNull);
    await expectUsable(repaired);
  });

  test('partial v16 keeps the inbox and restores change capture', () async {
    final db = await open('partial-inbox');
    await fillChat(db);
    await db.execute('DROP TRIGGER trg_sync_msg_ins');
    await db.execute('ALTER TABLE conversations DROP COLUMN modelTitle');
    await db.execute('ALTER TABLE messages DROP COLUMN retryPlugins');
    await DbHelper().bindAccount(null);
    final repaired = await open('partial-inbox');
    expect(await ChatStorageService.getConversationsWithLastMessage(), hasLength(1));
    expect(await repaired.rawQuery(
      "SELECT name FROM sqlite_master WHERE name = 'trg_sync_msg_ins'"), hasLength(1));
    await expectUsable(repaired);
  });

  final starts = {
    'v1': (1, _createV1),
    'v13': (13, _createV13),
    'owner v14': (14, _createOwnerV14),
    'sync v14': (14, _createSyncV14),
  };
  for (final MapEntry(key: name, value: (version, create)) in starts.entries) {
    test('$name upgrades to the fresh schema and keeps its rows', () async {
      final expected = await _schemaOf(await open('fresh'));
      final account = name.replaceAll(' ', '_');
      await seed(
        account,
        version,
        create,
        (d) => fillChat(d, uuids: version > 1),
      );

      final db = await open(account);
      expect(await _schemaOf(db), expected);
      await expectChatKept(db);
      expect(
        (await db.query('conversations')).single['ownerUid'],
        isNull,
        reason: 'an unknown owner must stay unknown',
      );
      await expectUsable(db);
    });
  }

  test('owner v14 keeps owners and starts with sync off', () async {
    await seed('owner', 14, _createOwnerV14, (d) async {
      await fillChat(
        d,
        conversation: {'ownerUid': 'uid-a', 'lastMessageDate': 1001},
      );
      await d.insert('conversations', {'id': 'unowned', 'title': 'Unowned'});
    });

    final db = await open('owner');
    final rows = await db.query('conversations', orderBy: 'id');
    expect(rows.map((r) => r['ownerUid']), ['uid-a', null]);
    expect(rows.map((r) => r['createdAt']), [1001, 0]);
    final control = (await db.query('sync_control')).single;
    expect(control['enabled'], 0);
    expect(await db.query('sync_outbox'), isEmpty);
  });

  test('sync v14 with sync on keeps its state and queues nothing', () async {
    late List<Map<String, Object?>> meta;
    await seed('synced', 14, _createSyncV14, (d) async {
      // createdAt stays 0, as chats saved by that build have it.
      await fillChat(d, conversation: {'lastMessageDate': 1001});
      await d.insert('messages', {
        'conversationId': 'old',
        'idx': 2,
        'text': 'no uuid',
        'ts': 1002,
      });
      await d.update('sync_control', {'enabled': 1});
      await d.insert('sync_state', {
        'kind': 'c',
        'entityId': 'old',
        'hash': 'h',
      });
      meta = await d.query('message_meta', orderBy: 'uuid');
    });

    final db = await open('synced');
    expect((await db.query('sync_control')).single['enabled'], 1);
    expect((await db.query('sync_state')).single['hash'], 'h');
    expect(await db.query('message_meta', orderBy: 'uuid'), meta);
    expect(await db.query('sync_outbox'), isEmpty);
    expect((await db.query('conversations')).single['createdAt'], 0);

    // The triggers still capture changes made after the upgrade.
    await ChatStorageService.saveConversation('new', 'New one', const []);
    expect((await db.query('sync_outbox')).single['entityId'], 'new');
  });

  test('legacy shared database is upgraded when an account adopts it', () async {
    await seed('', 14, _createOwnerV14, (d) async {
      await fillChat(d, conversation: {'ownerUid': 'uid-b'});
    });
    final db = await open('uid-a');
    await expectChatKept(db);
    expect((await db.query('conversations')).single['ownerUid'], 'uid-b');
    await expectUsable(db);
  });
}
