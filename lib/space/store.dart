import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:cortex/security/media_vault.dart';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'source.dart';

class SpaceFile {
  SpaceFile(this.path, this.title, this.timestamp, {this.source});
  final String? source;
  final String path;
  final String title;
  final int timestamp;
  String get name => MediaVault.label(path);
  String get extension => p.extension(path).toLowerCase();
  late final String key = sha256.convert(utf8.encode(source ?? MediaVault.persistent(path))).toString();
  bool get image => const {
    '.png', '.jpg', '.jpeg', '.webp', '.gif', '.heic', '.bmp', '.avif',
  }.contains(extension);
  bool get video => const {
    '.mp4', '.webm', '.mov', '.mkv', '.m4v',
  }.contains(extension);
  bool get audio => const {
    '.mp3', '.wav', '.aac', '.m4a', '.flac', '.ogg',
  }.contains(extension);
}

/// Edits are independent attachments. The original and its message stay intact.
class SpaceStore {
  SpaceStore(this.db, this.prefs, this.uid, this.resolveDocument);
  final Database db;
  final SharedPreferences prefs;
  final String? uid;
  final Future<File> Function(String) resolveDocument;

  String get _prefix => 'space.v1.${uid ?? "local-guest"}.';
  Set<String> _read(String name) =>
      (prefs.getStringList('$_prefix$name') ?? const <String>[]).toSet();

  Future<void> _set(String name, Set<String> values) async {
    if (!await prefs.setStringList('$_prefix$name', values.toList())) {
      throw StateError('Space preferences not saved');
    }
  }

  SpaceFile _item(String path, String title, int time) =>
      SpaceFile(path, title, time, source: SpaceSource.uri(prefs, MediaVault.persistent(path)));

  Future<bool> isVisible(SpaceFile file) async {
    if (!await available(file.path)) return false;
    final source = file.source;
    return source == null || await SpaceSource.exists(source);
  }

  Set<String> get favorites => _read('favorites');
  Future<void> favorite(SpaceFile file, bool value) {
    final keys = favorites;
    if (value) {
      keys.add(file.key);
    } else {
      keys.remove(file.key);
    }
    return _set('favorites', keys);
  }

  Future<void> hide(SpaceFile file) => _set('hidden', _read('hidden')..add(file.key));
  Future<void> restore(SpaceFile file) => _set('hidden', _read('hidden')..remove(file.key));

  static Future<File> savePng(File source, String owner, {Directory? root}) async {
    final documents = root ?? await getApplicationDocumentsDirectory();
    final folder = await Directory(p.join(documents.path, 'attachments')).create(recursive: true);
    final file = File(p.join(folder.path, '${const Uuid().v4()}.png'));
    try {
      await MediaVault.store(source, file, owner);
      return await MediaVault.open(file, expected: owner);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  Future<File> addEdit(File source, {Directory? root}) async {
    final copy = await savePng(source, uid ?? '', root: root);
    final path = MediaVault.persistent(copy.path);
    try {
      await _set('added', _read('added')..add(path));
      return copy;
    } catch (_) {
      await MediaVault.remove(path);
      rethrow;
    }
  }

  Future<String> importDocument(File source, String name) async {
    final owner = uid ?? '';
    final root = await getApplicationDocumentsDirectory();
    final folder = await Directory(p.join(root.path, 'attachments')).create(recursive: true);
    final suffix = p.extension(name);
    final ext = RegExp(r'^\.[a-zA-Z0-9]{1,12}$').hasMatch(suffix) ? suffix : '';
    final target = File(p.join(folder.path, '${const Uuid().v4()}$ext'));
    try {
      await MediaVault.store(source, target, owner);
      await MediaVault.rememberLabel(target.path, name, owner);
      return target.path;
    } catch (_) {
      await MediaVault.remove(target.path);
      rethrow;
    }
  }

  Future<bool> add(Iterable<String> paths) async {
    var accepted = false;
    final added = _read('added');
    final hidden = _read('hidden');
    for (final path in paths) {
      if (!await available(path)) continue;
      final normalized = p.normalize(path);
      accepted = true;
      added.add(normalized);
      hidden.remove(_item(normalized, '', 0).key);
    }
    if (!accepted) return false;
    await _set('added', added);
    await _set('hidden', hidden);
    return true;
  }

  static Future<bool> available(String path) async {
    if (!p.isAbsolute(path) || path.contains('\x00')) return false;
    try {
      return await FileSystemEntity.type(path, followLinks: false) ==
          FileSystemEntityType.file;
    } on FileSystemException {
      return false;
    }
  }

  static Iterable<String> _attachments(String raw) {
    if (!raw.trimLeft().startsWith('[')) return [raw];
    try {
      final list = jsonDecode(raw);
      if (list is List) return list.whereType<String>();
    } on FormatException {
      // A malformed attachment must not suppress other messages.
    }
    return const [];
  }

  static final _marker = RegExp(
    r'<<<WIDGET:code_execution>>>(.*?)<<<END>>>', dotAll: true,
  );

  Future<List<SpaceFile>> load() async {
    final rows = await db.rawQuery('''
      SELECT c.title, m.photoPath, m.ts,
        CASE WHEN m.isUser = 0 AND instr(m.text, '<<<WIDGET:code_execution>>>') > 0
          THEN m.text END AS card
      FROM conversations c JOIN messages m ON m.conversationId = c.id
      WHERE c.ownerUid IS ? AND (length(m.photoPath) > 0 OR
        (m.isUser = 0 AND instr(m.text, '<<<WIDGET:code_execution>>>') > 0))
      ORDER BY m.ts DESC, m.id DESC
    ''', [uid]);
    final files = <String, SpaceFile>{};
    final hidden = _read('hidden');
    void record(String path, String title, int timestamp) {
      if (!p.isAbsolute(path)) return;
      final normalized = p.normalize(path);
      files.putIfAbsent(normalized, () => _item(normalized, title, timestamp));
    }

    for (final row in rows) {
      final title = row['title'] as String? ?? '';
      final timestamp = row['ts'] as int? ?? 0;
      for (final path in _attachments(row['photoPath'] as String? ?? '')) {
        final shown = await MediaVault.display(path);
        if (shown != null) record(shown, title, timestamp);
      }
      for (final match in _marker.allMatches(row['card'] as String? ?? '')) {
        try {
          final data = jsonDecode(match[1]!);
          if (data is! Map || data['artifact_path'] is! String) continue;
          // Never accept model-supplied paths without the chat sandbox check.
          final path = data['artifact_path'] as String;
          if (!p.isAbsolute(path) || p.extension(path).length < 2) continue;
          final file = await resolveDocument(path);
          record(file.path, title, timestamp);
        } on Exception {
          continue;
        } on ArgumentError {
          continue;
        }
      }
    }
    for (final path in {..._read('added'), ..._read('restored')}) {
      final stat = await FileStat.stat(path);
      if (stat.type == FileSystemEntityType.file) {
        final shown = await MediaVault.display(path);
        if (shown != null) record(shown, '', stat.modified.millisecondsSinceEpoch);
      }
    }
    final visible = <SpaceFile>[];
    final candidates = files.values.where((f) => !hidden.contains(f.key)).toList();
    for (var i = 0; i < candidates.length; i += 16) {
      final batch = candidates.skip(i).take(16);
      final found = await Future.wait(batch.map((f) async {
        if (!await isVisible(f)) return null;
        await MediaVault.loadLabel(f.path);
        return f;
      }));
      visible.addAll(found.whereType<SpaceFile>());
    }
    final seen = <String>{};
    visible.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return visible.where((file) => seen.add(file.key)).toList();

  }
}
