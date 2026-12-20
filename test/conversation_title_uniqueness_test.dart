import 'dart:io';

import 'package:cortex/chat/services/database.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory root;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cortex_unique_chat_titles');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (_) async => root.path);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  test('new and renamed chats can share titles and reject stale AI renames', () async {
    final first = await ChatStorageService.saveConversation(
      'title-test-1',
      'Project notes',
      const [],
    );
    final second = await ChatStorageService.saveConversation(
      'title-test-2',
      'Project notes',
      const [],
    );
    await ChatStorageService.renameConversation('title-test-2', 'Draft');
    final renamed = await ChatStorageService.renameConversation(
      'title-test-2',
      'Project notes',
      source: 'test',
    );

    expect(first, 'Project notes');
    expect(second, 'Project notes');
    expect(renamed, 'Project notes');

    final stale = await ChatStorageService.renameConversation(
      'title-test-2',
      'Late AI title',
      expectedCurrentTitle: 'Draft',
      source: 'titlegen',
    );
    expect(stale, isNull);

    final rows = await (await DbHelper().db).query(
      'conversations',
      columns: ['title'],
      where: 'id IN (?, ?)',
      whereArgs: const ['title-test-1', 'title-test-2'],
      orderBy: 'id',
    );
    expect(rows.map((row) => row['title']), [
      'Project notes',
      'Project notes',
    ]);
  });
}
