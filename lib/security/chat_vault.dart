import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as paths;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

/// One random key per local account. Never replace a missing key on an
/// encrypted file, or let the platform driver try to repair it as plaintext.
class ChatVault {
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static Future<bool> plaintext(File file) async {
    if (!await file.exists() || await file.length() == 0) return false;
    final header = await file.open();
    try {
      return latin1.decode(await header.read(16)) == 'SQLite format 3\u0000';
    } finally {
      await header.close();
    }
  }

  static Future<String> keyFor(String name, {required bool existing}) async {
    final id = 'security.db.v1.${sha256.convert(utf8.encode(name))}';
    final saved = await _storage.read(key: id);
    if (saved != null && RegExp(r'^[A-Za-z0-9_-]{43}=$').hasMatch(saved)) {
      return saved;
    }
    if (existing || saved != null) throw StateError('Chat key unavailable');
    final random = Random.secure();
    final fresh = base64Url.encode(
      List.generate(32, (_) => random.nextInt(256)),
    );
    await _storage.write(key: id, value: fresh);
    if (await _storage.read(key: id) != fresh) {
      throw StateError('Chat key unavailable');
    }
    return fresh;
  }

  static Future<void> _checkDriver(cipher.Database db) async {
    final version = await db.rawQuery('PRAGMA cipher_version');
    if (version.isEmpty || version.first.values.first.toString().isEmpty) {
      throw StateError('SQLCipher unavailable');
    }
    await db.execute('PRAGMA temp_store=MEMORY');
  }

  static Future<cipher.Database> readOnly(File file) async {
    final key = await keyFor(paths.basename(file.path), existing: true);
    return cipher.openDatabase(
      file.path,
      password: key,
      readOnly: true,
      singleInstance: false,
      onConfigure: _checkDriver,
    );
  }

  static Future<cipher.Database> open(
    String path, {
    required int version,
    Future<void> Function(cipher.Database)? onOpen,
    required cipher.OnDatabaseCreateFn onCreate,
    required cipher.OnDatabaseVersionChangeFn onUpgrade,
  }) async {
    final guard = await File('$path.vault-lock').open(mode: FileMode.append);
    try {
      await guard.lock(FileLock.blockingExclusive);
      final original = File(path);
      final migrate = await plaintext(original);
      final existing = await original.exists() && await original.length() > 0;
      final key = await keyFor(
        paths.basename(path),
        existing: existing && !migrate,
      );
      if (migrate) await _convert(original, key);
      return await cipher.openDatabase(
        path,
        password: key,
        version: version,
        onConfigure: _checkDriver,
        onOpen: onOpen,
        onCreate: onCreate,
        onUpgrade: onUpgrade,
      );
    } finally {
      await guard.close();
    }
  }

  static Future<void> _convert(File original, String key) async {
    // Temporary file and final file are siblings. The original remains
    // authoritative until the copy can be reopened and verified.
    final tmp = File('${original.path}.vault-tmp');
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final stale = File('${tmp.path}$suffix');
      if (await stale.exists()) await stale.delete();
    }
    final out = await cipher.openDatabase(
      tmp.path,
      password: key,
      singleInstance: false,
      onConfigure: _checkDriver,
    );
    final counts = <String, int>{};
    late int revision;
    try {
      await out.rawQuery('PRAGMA journal_mode=DELETE');
      await out.execute("ATTACH DATABASE ? AS legacy KEY ''", [original.path]);
      await out.rawQuery('PRAGMA legacy.journal_mode=DELETE');
      revision =
          (await out.rawQuery('PRAGMA legacy.user_version')).single.values.first
              as int;
      final tables = await out.rawQuery(
        "SELECT name FROM legacy.sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
      );
      for (final table in tables) {
        final name = (table['name'] as String).replaceAll('"', '""');
        counts[name] =
            (await out.rawQuery('SELECT count(*) FROM legacy."$name"'))
                    .single
                    .values
                    .first
                as int;
      }
      // Android creates this table on first open, including an empty target.
      await out.execute('DROP TABLE IF EXISTS main.android_metadata');
      await out.rawQuery("SELECT sqlcipher_export('main','legacy')");
      await out.execute('PRAGMA main.user_version=$revision');
      await out.execute('DETACH DATABASE legacy');
    } finally {
      await out.close();
    }
    if (await plaintext(tmp) || await tmp.length() == 0) {
      throw StateError('Unencrypted copy');
    }
    final verify = await cipher.openDatabase(
      tmp.path,
      password: key,
      singleInstance: false,
      onConfigure: _checkDriver,
    );
    try {
      await verify.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      await verify.rawQuery('PRAGMA journal_mode=DELETE');
      if (await verify.getVersion() != revision ||
          (await verify.rawQuery('PRAGMA integrity_check'))
                  .single
                  .values
                  .first !=
              'ok') {
        throw StateError('Invalid chat migration');
      }
      for (final entry in counts.entries) {
        final count = (await verify.rawQuery(
          'SELECT count(*) FROM "${entry.key}"',
        )).single.values.first;
        if (entry.value != count) throw StateError('Incomplete chat migration');
      }
    } finally {
      await verify.close();
    }
    await cleanSidecars(original);
    await cleanSidecars(tmp);
    await tmp.rename(original.path);
  }

  // Only after closing both connections while holding the migration lock.
  // Android can leave an empty WAL or a persistent, zeroed rollback journal.
  // Never discard pending transactions or an unrecognized journal.
  static Future<void> cleanSidecars(File file) async {
    final wal = File('${file.path}-wal');
    final journal = File('${file.path}-journal');
    if (await wal.exists() && await wal.length() > 0) {
      throw StateError('Chat WAL pending');
    }
    if (await journal.exists() && await journal.length() > 0) {
      final header = await journal.open();
      try {
        if ((await header.read(8)).any((byte) => byte != 0)) {
          throw StateError('Chat journal pending');
        }
      } finally {
        await header.close();
      }
    }
    for (final sidecar in [journal, wal, File('${file.path}-shm')]) {
      if (await sidecar.exists()) await sidecar.delete();
    }
  }
}
