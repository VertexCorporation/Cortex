// Run as a Flutter entry point on a disposable Android/iOS test device.
// Uses a new temporary directory only. Does not sign in or contact Firebase.
import 'dart:io';

import 'package:cortex/security/chat_vault.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await Directory.systemTemp.createTemp('vault_check_');
  final file = File('${dir.path}/vault-probe.sqlite');
  try {
    final db = await openDatabase(
      file.path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE history(id INTEGER PRIMARY KEY, body TEXT)',
        );
      },
    );
    await db.insert('history', {'body': 'migration probe'});
    await db.close();
    for (var i = 0; i < 2; i++) {
      final migrated = await ChatVault.open(
        file.path,
        version: 2,
        onCreate: (_, _) async => throw StateError('Unexpected new file'),
        onUpgrade: (db, old, next) async {
          await db.execute(
            'ALTER TABLE history ADD COLUMN flag INTEGER DEFAULT 1',
          );
        },
      );
      final row = (await migrated.query('history')).single;
      if (row['body'] != 'migration probe' || row['flag'] != 1) {
        throw StateError('Record mismatch');
      }
      await migrated.close();
      if (await ChatVault.plaintext(file)) {
        throw StateError('Unexpected header');
      }
    }
    debugPrint('CORTEX_VAULT_CHECK_OK');
  } catch (e, s) {
    debugPrint(
      'CORTEX_VAULT_CHECK_FAILED ${e.runtimeType} ${s.toString().split('\n').take(6)}',
    );
  } finally {
    await dir.delete(recursive: true);
  }
}
