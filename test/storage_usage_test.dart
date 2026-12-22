import 'dart:convert';
import 'dart:io';

import 'package:cortex/chat/services/database.dart';
import 'package:cortex/library/backend/data/user.dart';
import 'package:cortex/library/backend/remove.dart';
import 'package:cortex/library/providers/local.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/data_sync/downloads.dart';
import 'package:cortex/sync/controller.dart';
import 'package:cortex/sync/storage_usage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The real controller needs Firebase; the screen only refreshes usage.
class _FakeSync extends ChangeNotifier implements SyncController {
  @override
  Future<void> refreshUsage({bool includeCloud = true}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final platformExternal = StorageUsageService.externalDirectory;
  late Directory root;

  String at(String path) => p.joinAll([root.path, ...path.split('/')]);

  File put(String path, int bytes, {bool old = true}) {
    final file = File(at(path))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(bytes, 1));
    if (old) {
      file.setLastModifiedSync(
        DateTime.now().subtract(const Duration(hours: 1)),
      );
    }
    return file;
  }

  Future<void> message(
    String uid, {
    String? attachment,
    String? artifact,
  }) async {
    await DbHelper().bindAccount(uid);
    final db = await DbHelper().db;
    // Databases created by the v14 schema currently lack this column.
    final columns = await db.rawQuery('PRAGMA table_info(conversations)');
    if (!columns.any((c) => c['name'] == 'ownerUid')) {
      await db.execute('ALTER TABLE conversations ADD COLUMN ownerUid TEXT');
    }
    await db.insert('conversations', {
      'id': 'c-$uid',
      'ownerUid': uid,
      'title': 'Chat',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final count = await db.query('messages');
    await db.insert('messages', {
      'uuid': '$uid-${count.length}',
      'conversationId': 'c-$uid',
      'idx': count.length,
      'isUser': artifact == null ? 1 : 0,
      'ts': 1,
      'photoPath': attachment,
      'text': artifact == null
          ? 'hi'
          : '<<<WIDGET:code_execution>>>'
                '${jsonEncode({'artifact_path': artifact})}<<<END>>>',
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('storage_usage');
    Directory(at('docs')).createSync();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => switch (call.method) {
        'getApplicationDocumentsDirectory' => at('docs'),
        'getApplicationSupportDirectory' => at('support'),
        'getTemporaryDirectory' => at('cache'),
        _ => null,
      },
    );
    StorageUsageService.externalDirectory = () async =>
        Directory(at('external'));
    await DbHelper().bindAccount('alice');
  });

  tearDown(() async {
    await DbHelper().bindAccount(null);
    StorageUsageService.externalDirectory = platformExternal;
    messenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  test('models in Android external storage count towards usage', () async {
    put('external/qwen.gguf', 1000);
    put('external/abandoned.gguf.tmp', 200);
    put('docs/user_models/local_1/mine.gguf', 30);
    final usage = await StorageUsageService.scan();
    expect(usage[StorageCategory.models], 1230);
  });

  test('clearing the cache keeps files used by chats of any account', () async {
    final junk = put('cache/nested/junk.bin', 100);
    final fresh = put('cache/fresh.bin', 1, old: false);
    final mine = put('cache/mine.jpg', 1);
    final theirs = put('cache/theirs.jpg', 1);
    final draft = put('cache/draft.jpg', 1);
    await message('bob', attachment: theirs.path);
    // Recorded before an app-container move.
    await message('alice', attachment: '["/old/container/mine.jpg"]');

    expect(await StorageUsageService.clearCache(keep: [draft.path]), 100);
    expect(junk.existsSync(), isFalse);
    for (final kept in [fresh, mine, theirs, draft]) {
      expect(kept.existsSync(), isTrue, reason: kept.path);
    }
  });

  test('nothing is cleared when chats cannot be read', () async {
    final photo = put('cache/photo.jpg', 1);
    put('docs/chat_broken.sqlite', 5000);
    await expectLater(StorageUsageService.clearCache(), throwsA(anything));
    expect(photo.existsSync(), isTrue);
  });

  test('models list leftovers but not running or imported ones', () async {
    final ready = put('external/ready.gguf', 30);
    put('support/leftover.gguf', 20);
    put('external/abandoned.gguf.tmp', 10);
    put('external/running.gguf.tmp', 99);
    put('docs/user_models/local_1/mine.gguf', 99);
    await UserModels.addDownloadedModel('ready', ready.path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('download_task_id_running', 'dio_1');
    final models = await StorageUsageService.downloadedModels();
    expect(
      [for (final m in models) (m.id, m.registered)],
      [('ready', true), ('leftover', false), ('abandoned', false)],
    );
  });

  test('documents of another account are not listed', () async {
    final mine = put('docs/Cortex/Documents/artifact_1/mine.docx', 5);
    final theirs = put('docs/Cortex/Documents/artifact_2/theirs.docx', 5);
    await message('bob', artifact: theirs.path);
    await message('alice', artifact: mine.path);
    final documents = await StorageUsageService.generatedDocuments();
    expect(documents.map((d) => d.name), ['mine.docx']);
    await expectLater(
      StorageUsageService.deleteLocalFile(theirs.path),
      throwsArgumentError,
    );
    expect(theirs.existsSync(), isTrue);
  });

  test('only listed locations can be deleted', () async {
    final document = put('docs/Cortex/Documents/artifact_1/a.docx', 1);
    final model = put('external/m.gguf', 1);
    await message('alice', artifact: document.path);
    await StorageUsageService.deleteLocalFile(document.path);
    await StorageUsageService.deleteLocalFile(model.path);
    expect(document.existsSync() || model.existsSync(), isFalse);

    put('docs/Cortex/Documents/keep.txt', 1);
    final chat = File(at('docs/chat_alice.sqlite'));
    final imported = put('docs/user_models/local_1/mine.gguf', 1);
    final traversal = p.join(
      at('docs/Cortex/Documents'),
      '..',
      '..',
      p.basename(chat.path),
    );
    for (final path in [chat.path, imported.path, traversal]) {
      await expectLater(
        StorageUsageService.deleteLocalFile(path),
        throwsArgumentError,
      );
    }
    expect(chat.existsSync() && imported.existsSync(), isTrue);
  });

  test(
    'download listing and deletion stay scoped to the active device account',
    () async {
      final dir = await StorageUsageService.syncedMediaDirectory();
      final item = File(p.join(dir.path, 'photo.png'))
        ..createSync(recursive: true);
      await DbHelper().bindAccount('bob');
      expect(await StorageUsageService.downloadedFiles(), isEmpty);
      await expectLater(
        StorageUsageService.deleteDownloaded([item.path]),
        throwsArgumentError,
      );
      expect(item.existsSync(), isTrue);
    },
  );

  test('uninstall deletes a model kept in external storage', () async {
    final model = put('external/qwen.gguf', 10);
    final unrelated = put('external/other.txt', 10);
    await UserModels.addDownloadedModel('qwen', model.path);
    await UserModels.addDownloadedModel('corrupt', unrelated.path);
    for (final id in ['qwen', 'corrupt']) {
      expect(
        await ModelRemoveService.uninstallDownloadedModel(id: id, title: id),
        isTrue,
      );
    }
    expect(model.existsSync(), isFalse);
    expect(unrelated.existsSync(), isTrue);
  });

  testWidgets('a leftover model is deleted only after confirmation', (
    tester,
  ) async {
    final model = put('external/leftover.gguf', 2048);
    // Real file access needs real time; frames are pumped in between.
    Future<void> settle(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      // Let a running route transition finish.
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: ModelLocalStateProvider()),
          ChangeNotifierProvider<SyncController>.value(value: _FakeSync()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('tr'),
          home: DownloadedFilesScreen(),
        ),
      ),
    );
    await settle(() => find.text('leftover').evaluate().isNotEmpty);
    expect(find.text('Kullanılmayan dosyalar'), findsOneWidget);
    expect(find.text('leftover'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(() => find.text('İptal').evaluate().isNotEmpty);
    await tester.tap(find.text('İptal'));
    await settle(() => find.text('İptal').evaluate().isEmpty);
    expect(model.existsSync(), isTrue);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(() => find.text('Sil').evaluate().isNotEmpty);
    await tester.tap(find.text('Sil'));
    await settle(() => find.text('İndirilen dosya yok').evaluate().isNotEmpty);
    expect(model.existsSync(), isFalse);
    expect(find.text('İndirilen dosya yok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
