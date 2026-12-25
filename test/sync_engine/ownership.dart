part of '../sync_engine_test.dart';

void _registerOwnership() {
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
