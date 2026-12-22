import 'dart:io';

import 'package:cortex/security/chat_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('vault keys persist per account and missing keys fail closed', () async {
    await expectLater(
      ChatVault.keyFor('existing', existing: true),
      throwsStateError,
    );
    final first = await ChatVault.keyFor('account-a', existing: false);
    expect(await ChatVault.keyFor('account-a', existing: true), first);
    expect(await ChatVault.keyFor('account-b', existing: false), isNot(first));
    FlutterSecureStorage.setMockInitialValues({});
    await expectLater(
      ChatVault.keyFor('account-a', existing: true),
      throwsStateError,
    );
  });

  test(
    'migration keeps pending changes and removes only inactive sidecars',
    () async {
      final dir = await Directory.systemTemp.createTemp('vault_journal');
      addTearDown(() => dir.delete(recursive: true));
      final db = File('${dir.path}/test.sqlite');
      final journal = File('${db.path}-journal');
      final wal = File('${db.path}-wal');
      final shm = File('${db.path}-shm');
      await journal.writeAsBytes([1, 2, 3]);
      await expectLater(ChatVault.cleanSidecars(db), throwsStateError);
      expect(await journal.readAsBytes(), [1, 2, 3]);
      await journal.writeAsBytes(List.filled(32, 0));
      await wal.writeAsBytes([1]);
      await expectLater(ChatVault.cleanSidecars(db), throwsStateError);
      expect(await wal.length(), 1);
      expect(await journal.exists(), isTrue);
      await wal.writeAsBytes([]);
      await shm.writeAsBytes([1]);
      await ChatVault.cleanSidecars(db);
      expect(await dir.list().isEmpty, isTrue);
    },
  );

  test('only a complete SQLite header is recognized for migration', () async {
    final dir = await Directory.systemTemp.createTemp('vault_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/test.sqlite');
    expect(await ChatVault.plaintext(file), false);
    await file.writeAsString('SQLite format 3');
    expect(await ChatVault.plaintext(file), false);
    await file.writeAsString('SQLite format 3\u0000test');
    expect(await ChatVault.plaintext(file), true);
    await file.writeAsBytes(List.filled(32, 255));
    expect(await ChatVault.plaintext(file), false);
  });
}
