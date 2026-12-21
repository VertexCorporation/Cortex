import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../chat/services/storage.dart';
import '../../library/backend/data/user.dart';

/// What a file on this device is used for.
enum StorageKind { models, files, chats, cache, other }

/// The app-owned directories that count towards on-device usage.
class StorageRoots {
  const StorageRoots({
    required this.documents,
    required this.support,
    required this.temp,
    this.databases,
    this.external,
  });

  final String documents;
  final String support;
  final String temp;
  final String? databases;

  /// Android only: downloaded models live here.
  final String? external;

  /// Directories the model downloader writes to.
  List<String> get modelDirs => {support, ?external}.toList();

  /// Documents Cortex generated for the user.
  String get generated => p.join(documents, 'Cortex', 'Documents');

  static Future<StorageRoots> resolve() async => StorageRoots(
    documents: (await getApplicationDocumentsDirectory()).path,
    support: (await getApplicationSupportDirectory()).path,
    temp: (await getTemporaryDirectory()).path,
    databases: await getDatabasesPath(),
    external: Platform.isAndroid
        ? (await getExternalStorageDirectory())?.path
        : null,
  );
}

class StoredFile {
  const StoredFile(this.path, this.bytes, this.modified);
  final String path;
  final int bytes;
  final DateTime modified;
  String get name => p.basename(path);
}

class StoredModel extends StoredFile {
  const StoredModel(
    super.path,
    super.bytes,
    super.modified, {
    required this.id,
    required this.registered,
  });

  /// Catalog id encoded in the file name.
  final String id;

  /// False for leftovers: an abandoned download or a file that survived an
  /// earlier uninstall. They take up space but the app cannot use them.
  final bool registered;
}

class StorageReport {
  const StorageReport(this.usage, this.models, this.documents);
  final Map<StorageKind, int> usage;
  final List<StoredModel> models;
  final List<StoredFile> documents;

  int operator [](StorageKind kind) => usage[kind] ?? 0;
  int get total => usage.values.fold(0, (sum, bytes) => sum + bytes);
  int get downloads =>
      [...models, ...documents].fold(0, (sum, f) => sum + f.bytes);
}

/// Measures and frees on-device storage. Everything here is local: it never
/// touches the network, so opening the page costs no backend reads.
class DeviceStorage {
  DeviceStorage({
    Future<StorageRoots> Function()? roots,
    Future<Set<String>> Function()? referencedFiles,
  }) : _roots = roots ?? StorageRoots.resolve,
       _referenced = referencedFiles ?? ChatStorageService.allMediaPaths;

  final Future<StorageRoots> Function() _roots;
  final Future<Set<String>> Function() _referenced;

  /// Newer temporary files may belong to a share, an edit or a file pick that
  /// is still running.
  static const cacheGrace = Duration(minutes: 10);

  /// [keep] holds extra paths in use, such as attachments in the composer.
  Future<StorageReport> measure({Iterable<String> keep = const []}) async {
    final roots = await _roots();
    final protected = await _protectedNames(keep);
    final prefs = await SharedPreferences.getInstance();
    final registered = (await UserModels.loadDownloadedModelPaths()).keys
        .toSet();
    final busy = {
      for (final key in prefs.getKeys())
        if (key.startsWith(_taskPrefix)) key.substring(_taskPrefix.length),
    };
    final now = DateTime.now();
    return Isolate.run(
      () => _measure(roots, protected, registered, busy, now),
    );
  }

  /// Deletes disposable temporary files and returns the bytes freed.
  Future<int> clearCache({Iterable<String> keep = const []}) async {
    final roots = await _roots();
    final protected = await _protectedNames(keep);
    final now = DateTime.now();
    return Isolate.run(() {
      var freed = 0;
      for (final file in _walk(roots.temp)) {
        if (!_disposable(file, roots, protected, now)) continue;
        try {
          File(file.path).deleteSync();
          freed += file.bytes;
        } on FileSystemException {
          // In use by the system; it stays counted as cache.
        }
      }
      return freed;
    });
  }

  /// Deletes one file listed by [measure]. Anything outside the download
  /// directories is refused.
  Future<void> delete(StoredFile file) async {
    final roots = await _roots();
    final path = p.normalize(file.path);
    final document = p.isWithin(roots.generated, path);
    if (!document &&
        !(_isModel(path) && roots.modelDirs.any((d) => p.isWithin(d, path)))) {
      throw ArgumentError('Not a downloaded file.');
    }
    final target = File(path);
    if (await target.exists()) await target.delete();
    final parent = target.parent;
    if (document &&
        p.isWithin(roots.generated, parent.path) &&
        await parent.exists() &&
        await parent.list().isEmpty) {
      await parent.delete();
    }
  }

  static const _taskPrefix = 'download_task_id_';

  // File names are compared instead of full paths: the app container can move
  // between updates, and Android exposes the same directory under two paths.
  Future<Set<String>> _protectedNames(Iterable<String> keep) async => {
    for (final path in await _referenced()) p.basename(path),
    for (final path in keep) p.basename(path),
  };
}

bool _isModel(String path) =>
    path.endsWith('.gguf') || path.endsWith('.gguf.tmp');

String _modelId(String root, String path) => p
    .split(p.relative(path, from: root))
    .join('/')
    .replaceFirst(RegExp(r'\.gguf(\.tmp)?$'), '');

bool _disposable(
  StoredFile file,
  StorageRoots roots,
  Set<String> protected,
  DateTime now,
) =>
    p.isWithin(roots.temp, file.path) &&
    !protected.contains(file.name) &&
    now.difference(file.modified) > DeviceStorage.cacheGrace &&
    // An open web view keeps handles into its own cache.
    !p
        .relative(file.path, from: roots.temp)
        .toLowerCase()
        .contains('webview');

Iterable<StoredFile> _walk(String root) sync* {
  final List<FileSystemEntity> entries;
  try {
    entries = Directory(root).listSync(followLinks: false);
  } on FileSystemException {
    return; // Missing or removed while scanning.
  }
  for (final entry in entries) {
    if (entry is Directory) {
      yield* _walk(entry.path);
    } else if (entry is File) {
      final stat = entry.statSync();
      if (stat.type == FileSystemEntityType.file) {
        yield StoredFile(entry.path, stat.size, stat.modified);
      }
    }
  }
}

StorageKind _kindOf(
  StoredFile file,
  StorageRoots roots,
  Set<String> protected,
  DateTime now,
) {
  final path = file.path;
  if (p.isWithin(roots.temp, path)) {
    return _disposable(file, roots, protected, now)
        ? StorageKind.cache
        : StorageKind.other;
  }
  if (_isModel(path)) return StorageKind.models;
  if (file.name.startsWith('chat.sqlite')) return StorageKind.chats;
  if (p.isWithin(roots.documents, path)) {
    final parts = p.split(p.relative(path, from: roots.documents));
    // Generated media is saved at the top level of the documents directory.
    final media = const {
      '.png', '.jpg', '.jpeg', '.webp', '.gif', '.heic', //
      '.mp4', '.mov', '.webm', '.mp3', '.wav', '.m4a', '.ogg', '.aac', '.flac',
    }.contains(p.extension(path).toLowerCase());
    if (parts.first == 'Cortex' ||
        parts.first == 'attachments' ||
        parts.length == 1 && media) {
      return StorageKind.files;
    }
  }
  return StorageKind.other;
}

StorageReport _measure(
  StorageRoots roots,
  Set<String> protected,
  Set<String> registered,
  Set<String> busy,
  DateTime now,
) {
  final usage = <StorageKind, int>{};
  final models = <StoredModel>[];
  final documents = <StoredFile>[];
  final seen = <String>{}; // Roots can be nested or identical.
  for (final root in [
    ...roots.modelDirs,
    roots.documents,
    roots.temp,
    ?roots.databases,
  ]) {
    for (final file in _walk(root)) {
      if (!seen.add(p.normalize(file.path))) continue;
      final kind = _kindOf(file, roots, protected, now);
      usage.update(kind, (v) => v + file.bytes, ifAbsent: () => file.bytes);
      if (kind == StorageKind.models && roots.modelDirs.contains(root)) {
        final id = _modelId(root, file.path);
        // A running or paused download belongs to the download manager.
        if (busy.contains(id)) continue;
        models.add(
          StoredModel(
            file.path,
            file.bytes,
            file.modified,
            id: id,
            registered: registered.contains(id) && file.path.endsWith('.gguf'),
          ),
        );
      } else if (p.isWithin(roots.generated, file.path)) {
        documents.add(file);
      }
    }
  }
  int largest(StoredFile a, StoredFile b) => b.bytes.compareTo(a.bytes);
  return StorageReport(
    usage,
    models..sort(largest),
    documents..sort(largest),
  );
}
