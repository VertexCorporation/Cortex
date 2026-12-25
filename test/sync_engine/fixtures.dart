part of '../sync_engine_test.dart';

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
