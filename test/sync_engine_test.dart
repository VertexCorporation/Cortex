// End-to-end tests for cloud sync: two simulated devices, each with its own
// real SQLite database (sqflite_common_ffi), talking to an in-memory fake of
// the Firestore remote. Covers change capture, hash-based write skipping,
// delta pulls, concurrent appends, deletion tombstones and wipe-everywhere.

import 'dart:io';

import 'package:cortex/sync/codec.dart';
import 'package:cortex/sync/engine.dart';
import 'package:cortex/sync/open_conversation.dart';
import 'package:cortex/sync/preferences.dart';
import 'package:cortex/sync/remote.dart';
import 'package:cortex/sync/schema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory stand-in for Firestore + Storage with server-assigned,
/// strictly increasing `updatedAt` values.
class FakeRemote implements SyncRemote {
  final Map<String, Map<String, Map<String, Object?>>> cols = {
    SyncRemote.conversations: {},
    SyncRemote.messages: {},
  };
  final Map<String, int> _ts = {};
  int _clock = 1000;
  int writes = 0;
  int reads = 0;
  int wipeEpoch = 0;
  int docBytes = 0;
  int mediaBytes = 0;
  final Set<String> media = {};
  final blobs = <String, List<int>>{};
  bool failDownload = false;

  @override
  Future<RemoteState> readState() async {
    reads++;
    return RemoteState(
      wipeEpoch: wipeEpoch,
      docBytes: docBytes,
      mediaBytes: mediaBytes,
    );
  }

  @override
  Future<void> commit(
    List<RemoteWrite> w, {
    int docBytesDelta = 0,
    int mediaBytesDelta = 0,
  }) async {
    for (final x in w) {
      writes++;
      final key = '${x.collection}/${x.id}';
      if (x.data == null) {
        cols[x.collection]!.remove(x.id);
        _ts.remove(key);
      } else {
        cols[x.collection]![x.id] = {...x.data!, 'deviceId': 'srv'};
        _ts[key] = ++_clock;
      }
    }
    docBytes += docBytesDelta;
    mediaBytes += mediaBytesDelta;
  }

  @override
  Future<RemotePage> pull(
    String collection,
    SyncCursor? after, {
    int limit = 300,
  }) async {
    final entries = cols[collection]!.entries.toList()
      ..sort((a, b) {
        final c = _ts['$collection/${a.key}']!.compareTo(
          _ts['$collection/${b.key}']!,
        );
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    final filtered = entries
        .where((e) {
          if (after == null) return true;
          final t = _ts['$collection/${e.key}']!;
          return t > after.updatedAtMicros ||
              (t == after.updatedAtMicros && e.key.compareTo(after.docId) > 0);
        })
        .take(limit)
        .toList();
    reads += filtered.isEmpty ? 1 : filtered.length;
    return RemotePage([
      for (final e in filtered)
        RemoteDoc(e.key, e.value, _ts['$collection/${e.key}']!),
    ], hasMore: filtered.length >= limit);
  }

  @override
  String mediaPathFor(String sha256) => 'media/$sha256';
  @override
  Future<bool> mediaExists(String remotePath) async =>
      media.contains(remotePath);
  @override
  Future<void> uploadMedia(File file, String remotePath, String mime) async {
    blobs[remotePath] = await file.readAsBytes();
    media.add(remotePath);
  }
  @override
  Future<void> downloadMedia(String remotePath, File destination) async {
    if (failDownload) throw const FileSystemException('offline');
    await destination.writeAsBytes(blobs[remotePath]!);
  }

  @override
  Future<void> deleteCloudData({required bool wipeEverywhere}) async {
    cols.forEach((_, v) => v.clear());
    _ts.clear();
    media.clear();
    docBytes = 0;
    mediaBytes = 0;
    if (wipeEverywhere) wipeEpoch++;
  }
}

/// One simulated device: its own database and engine, same account.
class Device {
  Device(this.name, this.remote);
  final String name;
  final FakeRemote remote;
  late Database db;
  late SyncEngine engine;
  late SyncPreferences prefs;

  Future<void> open() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onCreate: (d, _) async {
          await d.execute('''CREATE TABLE conversations (
            id TEXT PRIMARY KEY, title TEXT, modelId TEXT,
            modelTitle TEXT DEFAULT '', modelImagePath TEXT DEFAULT '',
            isStarred INTEGER DEFAULT 0, starredDate INTEGER DEFAULT 0,
            lastMessageDate INTEGER DEFAULT 0, isArchived INTEGER DEFAULT 0,
            ownerUid TEXT, ${SyncSchema.conversationColumnsV14})''');
          await d.execute('''CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT, conversationId TEXT,
            idx INTEGER, text TEXT, isUser INTEGER, photoPath TEXT,
            isReported INTEGER, model TEXT, includeInContext INTEGER, ts INTEGER,
            webSearchSources TEXT, toolSteps TEXT, isIncomplete INTEGER DEFAULT 0,
            flowParticipant TEXT)''');
          await d.execute(
            'CREATE UNIQUE INDEX messages_conv_idx ON messages(conversationId, idx)',
          );
          await d.execute(
            'CREATE TABLE recent_models (model_id TEXT PRIMARY KEY, last_used INTEGER)',
          );
          for (final s in SyncSchema.createStatements()) {
            await d.execute(s);
          }
        },
      ),
    );
    prefs = SyncPreferences.defaults()..enabled = true;
    engine = SyncEngine(
      uid: 'u1-$name',
      remote: remote,
      prefs: prefs,
      database: () async => db,
      mediaDirectory: () async =>
          Directory.systemTemp.createTemp('sync_media_$name'),
      onLocalDataChanged: (_, {bool reset = false}) {},
    );
    await engine.enable();
  }

  /// Mimics ChatStorageService.saveCurrentMessages: delete + re-insert. The
  /// chat belongs to this device's account unless [unowned] or [ownerUid].
  Future<void> saveChat(
    String convId,
    List<(String uuid, String text)> msgs, {
    String title = 'Chat',
    String? ownerUid,
    bool unowned = false,
    String? attachment,
  }) async {
    await db.insert('conversations', {
      'id': convId,
      'title': title,
      'ownerUid': unowned ? null : ownerUid ?? 'u1-$name',
      'lastMessageDate': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final batch = db.batch();
    batch.delete('messages', where: 'conversationId = ?', whereArgs: [convId]);
    for (var i = 0; i < msgs.length; i++) {
      batch.insert('messages', {
        'uuid': msgs[i].$1,
        'conversationId': convId,
        'idx': i,
        'text': msgs[i].$2,
        'photoPath': attachment,
        'isUser': i.isEven ? 1 : 0,
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<List<String>> texts(String convId) async => [
    for (final r in await db.query(
      'messages',
      where: 'conversationId = ?',
      whereArgs: [convId],
      orderBy: 'idx',
    ))
      r['text'] as String,
  ];
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OpenConversationTracker.set(null);
  });

  test('large video retains its retry without blocking a new text revision', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    final dir = await Directory.systemTemp.createTemp('limit');
    addTearDown(() => dir.delete(recursive: true));
    final video = File('${dir.path}/clip.mp4');
    final handle = await video.open(mode: FileMode.write);
    await handle.truncate(50 * 1024 * 1024);
    await handle.close();
    a.prefs.syncMedia = true;
    await a.saveChat('c', [('m', 'My video')], attachment: video.path);
    await expectLater(a.engine.run(), throwsStateError);
    expect(remote.cols[SyncRemote.messages]!['m']!['text'], 'My video');
    expect(remote.media, isEmpty);
    expect(await a.engine.pendingCount(), 1);
    expect(a.prefs.lastSuccessAt, isNull);
    expect(await video.length(), 50 * 1024 * 1024);
    await video.writeAsBytes([1, 2, 3]);
    await a.engine.run(manual: true);
    expect(remote.media, hasLength(1));
    expect(SyncCodec.mediaOf(remote.cols[SyncRemote.messages]!['m']!).single.mime, 'video/mp4');
    expect(await a.engine.pendingCount(), 0);
  });

  test('image and video round trip after failed download without false success', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();
    addTearDown(a.db.close);
    addTearDown(b.db.close);
    final dir = await Directory.systemTemp.createTemp('upload');
    addTearDown(() => dir.delete(recursive: true));
    final photo = await File('${dir.path}/photo.png').writeAsBytes([1, 2, 3]);
    final video = await File('${dir.path}/clip.mp4').writeAsBytes([4, 5, 6]);
    a.prefs.syncMedia = b.prefs.syncMedia = true;
    await a.saveChat('c', [('m', 'Both')],
        attachment: SyncCodec.encodeAttachmentPaths([photo.path, video.path]));
    await a.engine.run();
    expect(remote.media, hasLength(2));
    remote.failDownload = true;
    await expectLater(b.engine.run(), throwsA(isA<FileSystemException>()));
    expect(b.prefs.lastSuccessAt, isNull);
    expect(await b.engine.pendingCount(), 2);
    expect(await b.texts('c'), ['Both']);
    remote.failDownload = false;
    await b.engine.run();
    expect(await b.engine.pendingCount(), 0);
    final paths = SyncCodec.decodeAttachmentPaths((await b.db.query('messages')).single['photoPath']);
    expect(paths, hasLength(2));
    expect(paths.map((path) => File(path).readAsBytesSync().join()),
        unorderedEquals(['123', '456']));
    await File(paths.first).parent.delete(recursive: true);
  });

  test('attachment URLs require separate media consent', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    const url = 'https://example.invalid/attachment';
    await a.saveChat('chat', [('item', 'sample')], attachment: url);
    await a.engine.run();
    final messages = remote.cols[SyncRemote.messages]!;
    expect(messages['item']!['urls'], isEmpty);
    a.prefs.syncMedia = true;
    await a.engine.enqueueMessagesWithMedia();
    await a.engine.run();
    expect(messages['item']!['urls'], [url]);
  });

  test('chat written on A appears on B; unchanged re-saves cost no writes', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();

    await a.saveChat('c1', [('m1', 'hello'), ('m2', 'hi there')]);
    await a.engine.run();
    final writesAfterFirstPush = remote.writes;
    expect(writesAfterFirstPush, 3); // 1 chat + 2 messages

    // saveCurrentMessages rewrites the whole chat: nothing changed -> 0 writes.
    await a.saveChat('c1', [('m1', 'hello'), ('m2', 'hi there')]);
    await a.engine.run();
    expect(remote.writes, writesAfterFirstPush);

    await b.engine.run();
    expect(await b.texts('c1'), ['hello', 'hi there']);
  });

  test('first upload handles 18 writes and an oversized title', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    await a.saveChat(
      'initial',
      List.generate(17, (i) => ('m$i', 'text $i')),
      title: 'x' * 1001,
    );
    await a.engine.run();
    expect(remote.writes, 18);
    expect(
      remote.cols[SyncRemote.conversations]!['initial']!['title'],
      'x' * 1000,
    );
    expect((await a.db.query('conversations')).single['title'], 'x' * 1001);
    expect(SyncCodec.boundedText('a🔵b', 4), 'a');
    expect(await a.engine.pendingCount(), 0);
  });

  test(
    'Flux rows never leave the device, including after re-enabling sync',
    () async {
      final remote = FakeRemote();
      final a = Device('a', remote);
      await a.open();
      await a.saveChat('flux:private', [('hidden', 'not for sync')]);
      await a.saveChat('ordinary', [('normal', 'public')]);
      await a.engine.run();
      await a.engine.disable();
      await a.engine.enable();
      await a.engine.run();
      expect(remote.cols[SyncRemote.conversations]!.keys, ['ordinary']);
      expect(remote.cols[SyncRemote.messages]!.keys, ['normal']);
      expect(await a.engine.pendingCount(), 0);
    },
  );

  test('concurrent appends from two devices interleave without loss', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();

    await a.saveChat('c1', [('m1', 'q1'), ('m2', 'a1')]);
    await a.engine.run();
    await b.engine.run();

    await a.saveChat('c1', [('m1', 'q1'), ('m2', 'a1'), ('m3', 'from A')]);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await b.saveChat('c1', [('m1', 'q1'), ('m2', 'a1'), ('m4', 'from B')]);
    await a.engine.run();
    await b.engine.run();
    await a.engine.run();

    final onA = await a.texts('c1');
    final onB = await b.texts('c1');
    expect(onA, onB);
    expect(onA, ['q1', 'a1', 'from A', 'from B']);
  });

  test('a deleted chat never comes back', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();

    await a.saveChat('c1', [('m1', 'x'), ('m2', 'y')]);
    await a.engine.run();
    await b.engine.run();

    // B deletes the chat while A edits its title offline.
    await b.db.delete(
      'messages',
      where: 'conversationId = ?',
      whereArgs: ['c1'],
    );
    await b.db.delete('conversations', where: 'id = ?', whereArgs: ['c1']);
    await a.db.update(
      'conversations',
      {'title': 'Renamed'},
      where: 'id = ?',
      whereArgs: ['c1'],
    );

    await b.engine.run();
    await a.engine.run();
    await b.engine.run();

    expect(await a.db.query('conversations'), isEmpty);
    expect(await b.db.query('conversations'), isEmpty);
    // Message docs were hard-deleted with the chat (no per-message tombstones).
    expect(remote.cols[SyncRemote.messages], isEmpty);
  });

  test('changes to the open chat are deferred until it closes', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();

    await a.saveChat('c1', [('m1', 'one')]);
    await a.engine.run();
    await b.engine.run();

    await a.saveChat('c1', [('m1', 'one'), ('m2', 'two')]);
    await a.engine.run();
    // Both simulated devices share the tracker, so open the chat only once A
    // has pushed (A would otherwise hold back its own still-settling write).
    OpenConversationTracker.set('c1');
    await b.engine.run();
    expect(await b.texts('c1'), ['one']); // parked while open

    OpenConversationTracker.set(null);
    await b.engine.applyDeferred('c1');
    expect(await b.texts('c1'), ['one', 'two']);
  });

  test('delete everywhere wipes other devices on their next sync', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();

    await a.saveChat('c1', [('m1', 'x')]);
    await a.engine.run();
    await b.engine.run();
    expect(await b.texts('c1'), ['x']);

    await a.engine.deleteEverywhere();
    await b.engine.run();
    expect(await a.db.query('conversations'), isEmpty);
    expect(await b.db.query('conversations'), isEmpty);
  });

  test('chats received from the cloud belong to the syncing account', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();
    Future<Object?> ownerOnB(String id) async => (await b.db.query(
      'conversations',
      where: 'id = ?',
      whereArgs: [id],
    )).single['ownerUid'];

    await a.saveChat('c1', [('m1', 'hello')]);
    await a.engine.run();
    expect(
      remote.cols[SyncRemote.conversations]!['c1'],
      isNot(contains('ownerUid')),
    );
    final writes = remote.writes;
    await b.engine.run();
    expect(await ownerOnB('c1'), 'u1-b');

    // A message can arrive before its chat: the placeholder is owned too, and
    // stays owned once the chat document fills it.
    final chat = remote.cols[SyncRemote.conversations]!.remove('c1')!;
    await b.db.delete('sync_state');
    await b.db.delete('messages');
    await b.db.delete('conversations');
    await b.db.delete('sync_outbox');
    b.prefs.cursors.clear();
    await b.engine.run();
    expect(await ownerOnB('c1'), 'u1-b');
    remote.cols[SyncRemote.conversations]!['c1'] = chat;
    b.prefs.cursors.clear();
    await b.engine.run();
    expect(await ownerOnB('c1'), 'u1-b');
    expect((await b.db.query('conversations')).single['title'], 'Chat');
    expect(remote.writes, writes);
  });

  test('a remote update does not change the owner of a local chat', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();
    await a.saveChat('unowned', [('m1', 'x')]);
    await a.saveChat('other', [('m2', 'y')]);
    await a.engine.run();
    await b.engine.run();
    await b.db.update('conversations', {
      'ownerUid': null,
    }, where: "id = 'unowned'");
    await b.db.update('conversations', {
      'ownerUid': 'someone-else',
    }, where: "id = 'other'");
    await b.engine.run();

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await a.db.update('conversations', {'title': 'Renamed'});
    await a.engine.run();
    // FakeRemote's clock is far behind the wall clock, so a queued local edit
    // would win; the queue must be empty for the remote title to apply.
    expect(await b.engine.pendingCount(), 0);
    await b.engine.run();

    final rows = await b.db.query('conversations', orderBy: 'id');
    expect(rows.map((r) => r['title']), ['Chat', 'Chat']);
    expect(rows.map((r) => r['ownerUid']), ['someone-else', null]);
  });

  group('chats owned by another account', () {
    late FakeRemote remote;
    late Device a;
    late String ownFile;
    late String foreignFile;

    setUp(() async {
      remote = FakeRemote();
      a = Device('a', remote);
      await a.open();
      a.prefs.syncMedia = true;
      final dir = await Directory.systemTemp.createTemp('sync_owner_');
      addTearDown(() => dir.delete(recursive: true));
      ownFile = '${dir.path}/own.png';
      foreignFile = '${dir.path}/foreign.png';
      await File(ownFile).writeAsString('own');
      await File(foreignFile).writeAsString('foreign');
    });

    Future<void> saveBoth({String text = 'x'}) async {
      await a.saveChat(
        'own',
        [('m-own', text)],
        ownerUid: 'u1-a',
        attachment: ownFile,
      );
      await a.saveChat(
        'foreign',
        [('m-foreign', text)],
        ownerUid: 'someone-else',
        attachment: foreignFile,
      );
    }

    Future<void> expectOnlyOwnUploaded() async {
      expect(remote.cols[SyncRemote.conversations]!.keys, ['own']);
      expect(remote.cols[SyncRemote.messages]!.keys, ['m-own']);
      expect(remote.media, hasLength(1));
      expect(await a.engine.pendingCount(), 0);
      expect(await a.texts('foreign'), hasLength(1));
      expect(File(foreignFile).existsSync(), isTrue);
    }

    test('are not uploaded when sync is turned on', () async {
      a.prefs.enabled = false;
      await a.engine.disable();
      await saveBoth();
      a.prefs.enabled = true;
      await a.engine.enable();
      expect(await a.engine.pendingCount(), 2); // own chat + own message
      await a.engine.run();
      await expectOnlyOwnUploaded();
    });

    test('are not uploaded when edited while sync is on', () async {
      await saveBoth();
      await a.engine.run();
      await expectOnlyOwnUploaded();

      await saveBoth(text: 'edited');
      await a.db.update('conversations', {'title': 'Renamed'});
      await a.engine.run();
      await expectOnlyOwnUploaded();
      expect(await a.texts('foreign'), ['edited']);
    });

    test('are not uploaded when media sync is turned on', () async {
      a.prefs.syncMedia = false;
      await saveBoth();
      await a.engine.run();
      a.prefs.syncMedia = true;
      await a.engine.enqueueMessagesWithMedia();
      expect(await a.engine.pendingCount(), 1);
      await a.engine.run();
      await expectOnlyOwnUploaded();
    });

    test('that are already in the cloud are not deleted there', () async {
      // Uploaded by a version that did not look at the owner.
      await a.saveChat('c1', [('m1', 'x')]);
      await a.engine.run();
      await a.db.update('conversations', {'ownerUid': 'someone-else'});
      final cloud = {
        for (final e in remote.cols.entries) e.key: {...e.value},
      };
      final writes = remote.writes;

      await a.saveChat('c1', [('m1', 'edited')]);
      await a.engine.run();
      await a.engine.enable();
      await a.engine.run();

      expect(remote.writes, writes);
      expect(remote.cols, cloud);
      expect(await a.texts('c1'), ['edited']);

      // Deleting the chat by hand still removes the uploaded copy.
      await a.db.delete('messages');
      await a.db.delete('conversations');
      await a.engine.run();
      expect(remote.cols[SyncRemote.conversations]!['c1']!['deleted'], true);
      expect(remote.cols[SyncRemote.messages], isEmpty);
    });
  });

  group('chats with an unknown owner', () {
    late FakeRemote remote;
    late Device a;

    setUp(() async {
      remote = FakeRemote();
      a = Device('a', remote);
      await a.open();
      await a.saveChat('own', [('m-own', 'x')]);
      await a.saveChat('old', [('m-old', 'x')], unowned: true);
    });

    test('stay on the device even after re-enabling sync', () async {
      expect(await a.engine.unownedChatCount(), 1);
      await a.engine.run();
      await a.engine.enable();
      expect(await a.engine.pendingCount(), 2); // own chat + own message
      await a.engine.run();
      expect(remote.cols[SyncRemote.conversations]!.keys, ['own']);
      expect(remote.cols[SyncRemote.messages]!.keys, ['m-own']);
      expect(await a.texts('old'), ['x']);

      await a.engine.enable();
      await a.engine.run();
      expect(remote.cols[SyncRemote.messages]!.keys, ['m-own']);
      expect(await a.engine.unownedChatCount(), 1);
    });

    test('a cloud wipe preserves unknown and foreign chats', () async {
      await a.saveChat('foreign', [
        ('m-foreign', 'private'),
      ], ownerUid: 'other');
      await a.engine.deleteEverywhere();
      expect(await a.texts('own'), isEmpty);
      expect(await a.texts('foreign'), ['private']);
      expect(await a.texts('old'), ['x']);
    });

    test('a queued delete is cancelled on account switch', () async {
      final deletion = a.engine.deleteLocalOnly();
      a.engine.dispose();
      await expectLater(deletion, throwsStateError);
      expect(await a.texts('own'), ['x']);
    });
  });

  test('media opt-out excludes signed attachment URLs from the cloud', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    await a.saveChat('c1', [('m1', 'a file')]);
    await a.db.update('messages', {'photoPath': 'https://example.test/photo?secret=123'});
    await a.engine.run();
    final row = remote.cols[SyncRemote.messages]!['m1']!;
    expect(row['urls'], isEmpty);
    expect(row.toString(), isNot(contains('secret=123')));
  });

  test('payload hash ignores key order', () {
    expect(
      SyncCodec.hashOf({
        'a': 1,
        'b': [1, 2],
      }),
      SyncCodec.hashOf({
        'b': [1, 2],
        'a': 1,
      }),
    );
  });
}
