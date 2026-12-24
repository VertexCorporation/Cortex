import 'dart:convert';
import 'dart:io';

import 'package:cortex/space/store.dart';
import 'package:cortex/space/source.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Database db;
  late Directory root;
  late SpaceStore store;
  late File image, doc;
  late SharedPreferences prefs;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE conversations(id TEXT, ownerUid TEXT, title TEXT)');
    await db.execute('CREATE TABLE messages(id INTEGER PRIMARY KEY, conversationId TEXT, photoPath TEXT, text TEXT, ts INTEGER, isUser INTEGER)');
    await db.execute("INSERT INTO conversations VALUES ('c','alice','Chat'), ('d','bob','Other')");
    root = await Directory.systemTemp.createTemp('space_test');
    image = await File(p.join(root.path, 'image.png')).writeAsString('original');
    doc = await File(p.join(root.path, 'plan.pdf')).writeAsString('plan');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = SpaceStore(db, prefs, 'alice', (path) async {
      if (path != doc.path) throw ArgumentError();
      return doc;
    });
  });

  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<void> message(String? path, {String id = 'c', String? card, int user = 1}) async {
    await db.insert('messages', {
      'conversationId': id, 'isUser': user, 'ts': 42, 'photoPath': path,
      'text': card == null ? '' : '<<<WIDGET:code_execution>>>${jsonEncode({"artifact_path": card})}<<<END>>>',
    });
  }

  test('both directions, legacy paths, duplicate and missing files', () async {
    await message(jsonEncode([image.path, 'https://example.org/x', '/missing']));
    await message(image.path, user: 0);
    await message(null, card: doc.path, user: 0);
    expect((await store.load()).map((f) => f.path), unorderedEquals([doc.path, image.path]));
    await doc.delete();
    expect((await store.load()).single.path, image.path);
  });

  test('ignore foreign accounts, forged markers and malformed lists', () async {
    await message(image.path, id: 'd');
    await message('[bad', card: doc.path);
    await message(null, card: image.path, user: 0);
    expect(await store.load(), isEmpty);
  });

  test('hide persists without deleting the original or touching chat', () async {
    await message(image.path);
    final item = (await store.load()).single;
    await store.favorite(item, true);
    await store.hide(item);
    final reopened = SpaceStore(db, prefs, 'alice', store.resolveDocument);
    expect(await reopened.load(), isEmpty);
    expect(await image.readAsString(), 'original');
    expect((await db.query('messages')).single['photoPath'], image.path);
    await reopened.restore(item);
    expect(reopened.favorites, contains((await reopened.load()).single.key));
    await reopened.favorite(item, false);
    expect(reopened.favorites, isEmpty);
  });

  test('edits survive cache deletion and never replace the original', () async {
    await message(image.path);
    final temp = await File(p.join(root.path, 'copy.png')).writeAsString('first');
    final first = await store.addEdit(temp, root: root);
    await temp.writeAsString('second');
    final second = await store.addEdit(temp, root: root);
    await temp.delete();
    final reopened = SpaceStore(db, prefs, 'alice', store.resolveDocument);
    expect((await reopened.load()).map((f) => f.path),
        unorderedEquals([image.path, first.path, second.path]));
    expect(await first.readAsString(), 'first');
    expect(await second.readAsString(), 'second');
    expect(await image.readAsString(), 'original');
    expect(await SpaceStore(db, prefs, 'bob', store.resolveDocument).load(), isEmpty);
  });

  test('manual files stay private and track local deletion', () async {
    expect(await store.add(['https://example.org/item.pdf']), isFalse);
    expect(await store.add([doc.path]), isTrue);
    expect((await store.load()).single.name, 'plan.pdf');
    expect(await SpaceStore(db, prefs, 'bob', store.resolveDocument).load(), isEmpty);
    await doc.delete();
    expect(await store.load(), isEmpty);
  });

  test('source deleted while both cached PDFs remain', () async {
    final cached = await doc.copy(p.join(root.path, 'cached.pdf'));
    final sources = <String>{};
    for (final f in [doc, cached]) {
      final uri = 'content://downloads/document/${f.uri.pathSegments.last}';
      sources.add(uri);
      await prefs.setString('space.source.${sha256.convert(utf8.encode(f.path))}', uri);
    }
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SpaceSource.channel, (MethodCall call) async {
      expect(call.method, 'exists');
      return sources.contains(call.arguments);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SpaceSource.channel, null));
    await store.add([doc.path]);
    await message(cached.path);
    final files = await store.load();
    expect(files, hasLength(2));
    await store.hide(files.firstWhere((f) => f.path == doc.path));
    expect(sources, hasLength(2));
    expect((await store.load()).single.path, cached.path);
    sources.remove('content://downloads/document/cached.pdf');
    expect(await store.load(), isEmpty);
    expect(await doc.exists(), isTrue);
    expect(await cached.exists(), isTrue);
  });
}
