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

part 'sync_engine/ownership.dart';
part 'sync_engine/fixtures.dart';


/// In-memory stand-in for Firestore + Storage with server-assigned,
/// strictly increasing `updatedAt` values.

void main() {
  test('manual recovery assigns a stable ID to a legacy assistant reply', () async {
    final remote = FakeRemote();
    final device = Device('legacy', remote);
    await device.open();
    addTearDown(device.db.close);
    await device.saveChat('chat', [('q', 'question')]);
    await device.db.insert('messages', {
      'conversationId': 'chat', 'idx': 1, 'isUser': 0, 'text': 'reply', 'ts': 10,
    });
    await device.engine.run(manual: true);
    final replies = remote.cols[SyncRemote.messages]!.values.where((r) => r['text'] == 'reply');
    expect(replies.single['isUser'], false);
    final id = replies.single['id'];
    expect(id, isNotNull);
    await device.engine.run(manual: true);
    expect(replies.single['id'], id);
  });

  test('Space files respect media opt-in and restore without a chat', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();
    addTearDown(a.db.close);
    addTearDown(b.db.close);
    final root = await Directory.systemTemp.createTemp('space-test');
    addTearDown(() => root.delete(recursive: true));
    final file = await File('${root.path}/sample.txt').writeAsString('sample');
    final local = await SharedPreferences.getInstance();
    await local.setStringList('space.v1.u1-a.added', [file.path]);
    await a.engine.run(manual: true);
    expect(remote.blobs, isEmpty);
    a.prefs.syncMedia = true;
    b.prefs.syncMedia = true;
    await a.engine.run(manual: true);
    await b.engine.run(manual: true);
    final restored = local.getStringList('space.v1.u1-b.restored')!.single;
    expect(await File(restored).readAsString(), 'sample');
    expect(await b.db.query('messages'), isEmpty);
  });

  setUpAll(() {
    sqfliteFfiInit();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OpenConversationTracker.set(null);
  });

  test('cancel before a queued manual run leaves changes for the next run', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    await a.saveChat('change', [('m', 'pending')]);
    final writes = remote.writes;
    final pending = a.engine.run(manual: true);
    a.engine.cancelRun();
    await expectLater(pending, throwsA(isA<SyncCancelled>()));
    expect(remote.writes, writes);
    await a.engine.run(manual: true);
    expect(remote.writes, greaterThan(writes));
  });

  test('large UTF-8 rows sync with truncation without changing local text', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    final text = 'a' + '🔵' * 550000;
    await a.saveChat('long', [('big', text)]);
    await a.engine.run(manual: true);
    final row = remote.cols[SyncRemote.messages]!['big']!;
    expect(row['textTruncated'], isTrue);
    expect(row['text'], SyncCodec.boundedText(text, kMaxSyncedTextChars));
    expect(await a.texts('long'), [text]);
    expect(await a.engine.pendingCount(), 0);
  });

  test('manual sync repairs missed capture and transfers history once', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    final b = Device('b', remote);
    await a.open();
    await b.open();
    addTearDown(a.db.close);
    addTearDown(b.db.close);
    await a.db.update('sync_control', {'enabled': 0});
    await a.saveChat('c1', [('m1', 'recovered')]);
    expect(await a.engine.pendingCount(), 0);
    await a.engine.run(manual: true);
    await a.engine.run(manual: true);
    expect(remote.writes, 2);
    await b.engine.run();
    expect(await b.texts('c1'), ['recovered']);
  });

  test('a settling open message cannot report successful manual upload', () async {
    final remote = FakeRemote();
    final a = Device('a', remote);
    await a.open();
    addTearDown(a.db.close);
    OpenConversationTracker.set('c1');
    addTearDown(() => OpenConversationTracker.set(null));
    await a.saveChat('c1', [('m1', 'typing')]);
    final report = await a.engine.run(manual: true);
    expect(report.pending, isTrue);
    expect(a.prefs.lastSuccessAt, isNull);
    OpenConversationTracker.set(null);
    expect((await a.engine.run(manual: true)).pending, isFalse);
    expect(remote.cols[SyncRemote.messages]!['m1']!['text'], 'typing');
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

  test('manual refresh keeps the chat open and rolls back when busy', () async {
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

    addTearDown(() => OpenConversationTracker.set(null));
    await expectLater(b.engine.refreshOpenChat('c1', () => false),
        throwsA(isA<SyncCancelled>()));
    expect(await b.texts('c1'), ['one']);
    await b.engine.refreshOpenChat('c1', () => true);
    expect(await b.texts('c1'), ['one', 'two']);
    expect(OpenConversationTracker.isOpen('c1'), isTrue);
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

  _registerOwnership();

}
