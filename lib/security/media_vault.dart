import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'chat_vault.dart';

/// File format: magic, file ID, plaintext size, authenticated chunks.
/// Each chunk binds the complete header, logical filename and its position.
/// An empty input has one authenticated empty chunk.
class MediaCipher {
  static final _aes = AesGcm.with256bits();
  static final _magic = ascii.encode('CTXMEDIA1');
  static const block = 256 * 1024;

  static Future<bool> sealed(File file) async {
    final f = await file.open();
    try {
      return listEquals(await f.read(_magic.length), _magic);
    } finally {
      await f.close();
    }
  }

  static Future<Uint8List> preview(File source, SecretKey key, String name) async {
    final reader = await source.open();
    final result = BytesBuilder(copy: false);
    try {
      await _process(reader, key, name, true, (bytes) async {
        result.add(bytes);
      });
      return result.takeBytes();
    } finally {
      await reader.close();
    }
  }

  static Future<void> _process(
    RandomAccessFile reader,
    SecretKey key,
    String name,
    bool decrypt,
    Future<void> Function(List<int>) write,
  ) async {
    final length = await reader.length();
    final headerLength = _magic.length + 12 + 8;
    final header = decrypt
        ? await reader.read(headerLength)
        : Uint8List.fromList([
            ..._magic,
            ..._aes.newNonce(),
            ...(ByteData(8)..setUint64(0, length)).buffer.asUint8List(),
          ]);
    if (header.length != headerLength ||
        !listEquals(header.sublist(0, _magic.length), _magic)) {
      throw const FormatException('Invalid media header');
    }
    final size = ByteData.sublistView(header).getUint64(headerLength - 8);
    if (size < 0 || size > length) {
      throw const FormatException('Invalid media size');
    }
    final count = size == 0 ? 1 : (size + block - 1) ~/ block;
    if (decrypt && length != headerLength + size + count * 28) {
      throw const FormatException('Incomplete media');
    }
    if (!decrypt) await write(header);
    for (int i = 0; i < count; i++) {
      final n = (size - i * block).clamp(0, block).toInt();
      final chunk = await reader.read(n + (decrypt ? 28 : 0));
      if (chunk.length != n + (decrypt ? 28 : 0)) {
        throw const FormatException('Short media read');
      }
      final aad = [
        ...header,
        ...(ByteData(8)..setUint64(0, i)).buffer.asUint8List(),
        ...utf8.encode(name),
      ];
      if (decrypt) {
        final box = SecretBox.fromConcatenation(
          chunk,
          nonceLength: 12,
          macLength: 16,
        );
        await write(
          await _aes.decrypt(box, secretKey: key, aad: aad),
        );
      } else {
        final box = await _aes.encrypt(chunk, secretKey: key, aad: aad);
        await write(box.concatenation());
      }
    }
    if (await reader.length() != length) {
      throw StateError('Media changed');
    }
  }

  static Future<void> transform(
    File source,
    File destination,
    SecretKey key,
    String name, {
    required bool decrypt,
  }) async {
    if (decrypt && source.absolute.path == destination.absolute.path) {
      throw ArgumentError();
    }
    await destination.parent.create(recursive: true);
    final temp = await destination.parent.createTemp('.vault-');
    final tmp = File(p.join(temp.path, 'data'));
    try {
      final reader = await source.open();
      try {
        final writer = await tmp.open(mode: FileMode.write);
        try {
          await _process(reader, key, name, decrypt, (bytes) async {
            await writer.writeFrom(bytes);
          });
          await writer.flush();
        } finally {
          await writer.close();
        }
      } finally {
        await reader.close();
      }
      await tmp.rename(destination.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
      await temp.delete();
    }
  }
}

class MediaVault {
  static bool get enabled => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  static String get owner =>
      enabled ? (FirebaseAuth.instance.currentUser?.uid ?? '') : '';
  static Future<void> sealArtifact(File file, String uid) async {
    if (!enabled) return;
    try {
      await store(file, file, uid);
    } catch (_) {
      // Only called on a newly created tool output, never on the input file.
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  static Future<void> download(
    File dest,
    String uid,
    Future<void> Function(File) transfer,
  ) async {
    if (!enabled) return transfer(dest);
    await _cleanup;
    final root = await _cache();
    await root.create(recursive: true);
    final dir = await root.createTemp('transfer-');
    final tmp = File(p.join(dir.path, 'download'));
    try {
      await transfer(tmp);
      final digest = (await sha256.bind(tmp.openRead()).first).toString();
      if (digest != p.basenameWithoutExtension(dest.path)) {
        throw const FormatException('Invalid media content');
      }
      await store(tmp, dest, uid);
    } finally {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  static Future<Uint8List> thumbnail(String path) async {
    final source = File(persistent(path));
    if (!enabled) return source.readAsBytes();
    final uid = owner;
    final epoch = _epoch;
    final generation = visibility.value;
    void check() {
      if (_hidden || epoch != _epoch || uid != owner ||
          generation != visibility.value) {
        throw StateError('Preview expired');
      }
    }

    check();
    await _cleanup;
    check();
    if (await source.length() > 32 * 1024 * 1024) {
      throw const FormatException('Image too large for thumbnail');
    }
    final bytes = await _ensureSealed(source, uid, epoch)
        ? await MediaCipher.preview(
            source, await _key(uid, true), p.basename(source.path),
          )
        : await source.readAsBytes();
    check();
    return bytes;
  }

  static Future<String?> display(String path) async {
    if (!enabled || !p.isAbsolute(path)) return path;
    try {
      return (await open(File(path))).path;
    } catch (_) {
      return null;
    }
  }

  // Store picker labels under the same vault policy as the attachment.
  // Never use a provider-supplied name as a path component.
  static final _labels = <String,String>{};
  static String label(String path) => _labels[persistent(path)] ?? p.basename(path);

  static Future<void> rememberLabel(String path, String raw, String uid) async {
    final name = raw.split(RegExp(r'[/\\]')).last.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
    if (name.isEmpty || name.length > 512 || uid != owner) return;
    await saveBytes(Uint8List.fromList(utf8.encode(name)), File('$path.label'), uid);
    if (uid == owner) _labels[path] = name;
  }

  static Future<String> loadLabel(String path) async {
    final original = persistent(path);
    final uid = owner;
    if (!_labels.containsKey(original) && p.isAbsolute(original) &&
        (p.basename(p.dirname(original)) == 'attachments' ||
            p.basename(p.dirname(p.dirname(original))) == 'synced_media')) {
      try {
        final sidecar = File('$original.label');
        if (await sidecar.exists() && await sidecar.length() <= 4096) {
          final name = await (await open(sidecar, expected: uid)).readAsString();
          if (uid == owner && name.isNotEmpty) _labels[original] = name;
        }
      } catch (_) {
        // Older attachments have no saved label.
      }
    }
    return label(path);
  }

  static Future<void> remove(String path) async {
    final file = File(persistent(path));
    _labels.remove(file.path);
    if (p.basename(file.parent.path) == 'attachments') {
      final labelFile = File('${file.path}.label');
      await forget(labelFile.path);
      if (await labelFile.exists()) await labelFile.delete();
    }
    await forget(file.path);
    if (await file.exists()) await file.delete();
  }

  static String scope(String uid) =>
      sha256.convert(utf8.encode('media.v1:$uid')).toString();
  static final _paths = <String, String>{};
  static final _keys = <String, Future<SecretKey>>{};
  static final _opening = <String, Future<File>>{};
  static Future<void> _cleanup = Future.value();
  static int _epoch = 0;
  static bool _hidden = false;
  static final visibility = ValueNotifier<int>(0);
  static bool get previewsHidden => _hidden;
  static bool inUse(String path) => _paths.containsKey(path);
  static String persistent(String path) => _paths[path] ?? path;
  static List<String> paths(Iterable<String> values) =>
      values.map(persistent).toList();
  static Future<Directory> _cache() async => Directory(
    p.join((await getTemporaryDirectory()).path, 'cortex_media_v1'),
  );

  // Keep the mapping so messages saved while locked still reference ciphertext.
  static Future<void> hidePreviews() async {
    if (!enabled) return;
    _hidden = true;
    visibility.value++;
    final pending = _opening.values.toList();
    for (final task in pending) {
      try { await task; } catch (_) {}
    }
    for (final path in _paths.keys.toList()) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        debugPrint('[MediaVault] Preview cleanup unavailable');
      }
    }
  }

  static Future<void> resumePreviews() async {
    if (!_hidden) return;
    _hidden = false;
    visibility.value++;
    final epoch = _epoch;
    for (final original in _paths.values.toSet()) {
      if (_hidden || _epoch != epoch) return;
      await display(original);
    }
  }

  static Future<void> clear() async {
    if (!enabled) return;
    _epoch++;
    visibility.value++;
    _keys.clear();
    _opening.clear();
    _labels.clear();
    _paths.clear();
    _cleanup = _cleanup.then((_) async {
      try {
        final dir = await _cache();
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (_) {
        debugPrint('[MediaVault] Temporary cleanup unavailable');
      }
    });
    await _cleanup;
  }

  static Future<SecretKey> _key(String uid, bool existing) {
    final id = scope(uid);
    return _keys[id] ??= ChatVault.keyFor('media.$id', existing: existing)
        .then<SecretKey>((v) => SecretKey(base64Url.decode(v)))
        .catchError((Object e) {
          _keys.remove(id);
          throw e;
        });
  }

  static Future<File> store(File source, File target, String uid) async {
    if (!enabled) return source.copy(target.path);
    final epoch = _epoch;
    await _cleanup;
    if (uid != owner || epoch != _epoch) throw StateError('Account changed');
    final key = await _key(uid, false);
    await MediaCipher.transform(
      source,
      target,
      key,
      p.basename(target.path),
      decrypt: false,
    );
    if (uid != owner || epoch != _epoch) throw StateError('Account changed');
    return target;
  }

  static Future<File> saveBytes(
    Uint8List bytes,
    File target,
    String uid,
  ) async {
    if (!enabled) return target.writeAsBytes(bytes);
    await _cleanup;
    final root = await _cache();
    await root.create(recursive: true);
    final dir = await root.createTemp('incoming-');
    final tmp = File(p.join(dir.path, 'input'));
    try {
      await tmp.writeAsBytes(bytes);
      await store(tmp, target, uid);
      return await open(target, expected: uid);
    } finally {
      if (await tmp.exists()) await tmp.delete();
      if (await dir.exists()) await dir.delete();
    }
  }

  static Future<File> open(File file, {String? expected}) async {
    if (!enabled || !p.isAbsolute(file.path)) return file;
    if (_hidden) throw StateError('Previews locked');
    final uid = expected ?? owner;
    if (uid != owner) throw StateError('Account changed');
    final epoch = _epoch;
    final path = persistent(file.path);
    final id = '$epoch:${scope(uid)}:$path';
    return _opening[id] ??= _read(File(path), uid, epoch).whenComplete(() {
      _opening.remove(id);
    });
  }

  // Grid tiles and the full-screen viewer can request the same legacy file.
  static final _sealing = <(int, String, String), Future<bool>>{};

  static Future<bool> _ensureSealed(File file, String uid, int epoch) {
    final id = (epoch, uid, file.path);
    return _sealing[id] ??= _migrate(file, uid, epoch).whenComplete(() {
      _sealing.remove(id);
    });
  }

  static Future<bool> _migrate(File file, String uid, int epoch) async {
    if (!await MediaCipher.sealed(file)) {
      // Never rewrite picker originals or external paths.
      final docs = (await getApplicationDocumentsDirectory()).path;
      final parent = p.dirname(file.path);
      if ((parent != docs && parent != p.join(docs, 'attachments')) ||
          !RegExp(
            r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}\.[a-zA-Z0-9]{1,12}$',
          ).hasMatch(p.basename(file.path)) ||
          await FileSystemEntity.isLink(file.path)) {
        return false;
      }
      final legacy = File('${file.path}.protected');
      await MediaCipher.transform(
        file,
        legacy,
        await _key(uid, false),
        p.basename(file.path),
        decrypt: false,
      );
      if (uid != owner || epoch != _epoch) throw StateError('Account changed');
      await legacy.rename(file.path);
    }
    return true;
  }

  static Future<File> _read(File file, String uid, int epoch) async {
    await _cleanup;
    if (uid != owner || epoch != _epoch) throw StateError('Account changed');
    if (!await file.exists()) return file;
    if (!await _ensureSealed(file, uid, epoch)) return file;
    final name = p.basename(file.path);
    final cache = await _cache();
    final output = File(
      p.join(
        cache.path,
        scope(uid),
        sha256.convert(utf8.encode(file.path)).toString(),
        name,
      ),
    );
    if (_paths[output.path] != file.path || !await output.exists()) {
      final key = await _key(uid, true);
      await MediaCipher.transform(file, output, key, name, decrypt: true);
    }
    if (uid != owner || epoch != _epoch) {
      if (await output.exists()) await output.delete();
      throw StateError('Account changed');
    }
    _paths[output.path] = file.path;
    return output;
  }

  static Future<void> forget(String path) async {
    final original = persistent(path);
    final copies = _paths.keys.where((k) => _paths[k] == original).toList();
    for (final copy in copies) {
      _paths.remove(copy);
      final file = File(copy);
      if (await file.exists()) await file.delete();
    }
  }
}
