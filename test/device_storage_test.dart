import 'dart:io';

import 'package:cortex/library/backend/data/user.dart';
import 'package:cortex/library/backend/remove.dart';
import 'package:cortex/settings/services/storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late StorageRoots roots;
  var referenced = <String>{};
  late DeviceStorage storage;

  File put(String path, int bytes, {bool old = true}) {
    final file = File(p.joinAll([root.path, ...path.split('/')]))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(bytes, 1));
    if (old) {
      file.setLastModifiedSync(
        DateTime.now().subtract(const Duration(hours: 1)),
      );
    }
    return file;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('device_storage');
    String at(String name) => p.join(root.path, name);
    roots = StorageRoots(
      documents: at('docs'),
      support: at('support'),
      temp: at('cache'),
      databases: at('databases'),
      external: at('external'),
    );
    referenced = {};
    storage = DeviceStorage(
      roots: () async => roots,
      referencedFiles: () async => referenced,
    );
  });
  tearDown(() => root.delete(recursive: true));

  test('every file is counted once under what it is used for', () async {
    put('external/qwen.gguf', 1000);
    put('docs/user_models/local_1/mine.gguf', 500);
    put('docs/chat.sqlite', 40);
    put('docs/chat.sqlite-wal', 2);
    put('docs/attachments/a.pdf', 30);
    put('docs/Cortex/Documents/artifact_1/report.docx', 20);
    put('docs/generated.png', 10);
    put('docs/model_images/cover.png', 7);
    put('databases/cortex_models_v2.db', 5);
    put('cache/share.jpg', 3);

    final report = await storage.measure();
    expect(report[StorageKind.models], 1500);
    expect(report[StorageKind.chats], 42);
    expect(report[StorageKind.files], 60);
    expect(report[StorageKind.other], 12);
    expect(report[StorageKind.cache], 3);
    expect(report.total, 1617);
    expect(report.documents.single.name, 'report.docx');
  });

  test('missing directories and shared roots do not break the total', () async {
    expect((await storage.measure()).total, 0);
    roots = StorageRoots(
      documents: roots.documents,
      support: roots.support,
      temp: roots.temp,
      databases: roots.documents,
      external: roots.support,
    );
    put('docs/chat.sqlite', 4);
    put('support/m.gguf', 6);
    final report = await storage.measure();
    expect(report.total, 10);
    expect(report.models, hasLength(1));
  });

  test('clearing the cache keeps everything still in use', () async {
    final junk = put('cache/nested/junk.bin', 100);
    final fresh = put('cache/fresh.bin', 1, old: false);
    final message = put('cache/in-message.jpg', 1);
    final draft = put('cache/draft.jpg', 1);
    final web = put('cache/WebView/data', 1);
    final chat = put('docs/chat.sqlite', 1);
    final model = put('external/m.gguf', 1);
    // The recorded path predates an app-container move.
    referenced = {'/old/container/cache/in-message.jpg'};

    expect((await storage.measure(keep: [draft.path]))[StorageKind.cache], 100);
    expect(await storage.clearCache(keep: [draft.path]), 100);
    expect(junk.existsSync(), isFalse);
    for (final kept in [fresh, message, draft, web, chat, model]) {
      expect(kept.existsSync(), isTrue, reason: kept.path);
    }
    expect((await storage.measure(keep: [draft.path]))[StorageKind.cache], 0);
  });

  test('nothing is cleared when message references cannot be read', () async {
    final file = put('cache/photo.jpg', 1);
    final broken = DeviceStorage(
      roots: () async => roots,
      referencedFiles: () async => throw StateError('locked'),
    );
    await expectLater(broken.clearCache(), throwsStateError);
    expect(file.existsSync(), isTrue);
  });

  test('downloads list ready models and leftovers, not running or custom ones',
      () async {
    final ready = put('external/ready.gguf', 30);
    put('external/leftover.gguf', 20);
    put('external/abandoned.gguf.tmp', 10);
    put('external/running.gguf.tmp', 99);
    put('docs/user_models/local_1/mine.gguf', 99);
    await UserModels.addDownloadedModel('ready', ready.path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('download_task_id_running', 'dio_1');

    final models = (await storage.measure()).models;
    expect(
      [for (final m in models) (m.id, m.registered)],
      [('ready', true), ('leftover', false), ('abandoned', false)],
    );
  });

  test('delete removes listed files and refuses everything else', () async {
    put('docs/Cortex/Documents/artifact_1/a.docx', 1);
    put('external/m.gguf', 1);
    final report = await storage.measure();
    await storage.delete(report.documents.single);
    await storage.delete(report.models.single);
    final after = await storage.measure();
    expect(after.total, 0);
    expect(
      Directory(p.join(roots.generated, 'artifact_1')).existsSync(),
      isFalse,
    );

    final chat = put('docs/chat.sqlite', 1);
    final mine = put('docs/user_models/local_1/mine.gguf', 1);
    for (final file in [chat, mine]) {
      await expectLater(
        storage.delete(StoredFile(file.path, 1, DateTime.now())),
        throwsArgumentError,
      );
      expect(file.existsSync(), isTrue);
    }
    final escape = p.join(roots.generated, '..', '..', 'chat.sqlite');
    await expectLater(
      storage.delete(StoredFile(escape, 1, DateTime.now())),
      throwsArgumentError,
    );
    expect(chat.existsSync(), isTrue);
  });

  test('uninstall deletes a model stored in Android external storage',
      () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => roots.support);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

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
    expect(await UserModels.loadDownloadedModelPaths(), isEmpty);
  });
}
