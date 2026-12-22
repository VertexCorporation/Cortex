// lib/sync/codec.dart
//
// Pure mapping between local SQLite rows and remote sync documents, plus the
// content hash used to skip uploads that would not change anything. Kept free
// of Flutter/Firebase imports so it is unit-testable in isolation.

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Remote document schema version. Bump when the payload shape changes.
const int kSyncSchemaVersion = 1;

/// Firestore rejects documents over 1 MiB; keep a safety margin for metadata.
const int kMaxSyncedTextChars = 700 * 1024;

/// A media file referenced by a synced message, stored content-addressed.
class SyncMediaRef {
  const SyncMediaRef({
    required this.sha256,
    required this.remotePath,
    required this.mime,
    required this.sizeBytes,
    this.name = '',
  });

  final String sha256;
  final String remotePath;
  final String mime;
  final int sizeBytes;
  final String name;

  Map<String, Object?> toMap() => {
    'sha256': sha256,
    'path': remotePath,
    'mime': mime,
    'size': sizeBytes,
    'name': name,
  };

  static SyncMediaRef? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final sha = raw['sha256'];
    final path = raw['path'];
    if (sha is! String || path is! String || sha.isEmpty || path.isEmpty) {
      return null;
    }
    return SyncMediaRef(
      sha256: sha,
      remotePath: path,
      mime: (raw['mime'] as String?) ?? 'application/octet-stream',
      sizeBytes: (raw['size'] as num?)?.toInt() ?? 0,
      name: (raw['name'] as String?) ?? '',
    );
  }
}

class SyncCodec {
  const SyncCodec._();

  // ---------------------------------------------------------------------------
  // Attachments column (`messages.photoPath`): legacy single path or JSON list.
  // ---------------------------------------------------------------------------

  static List<String> decodeAttachmentPaths(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return const [];
    final value = raw.trim();
    if (value.startsWith('[')) {
      try {
        return (jsonDecode(value) as List)
            .whereType<String>()
            .where((p) => p.isNotEmpty)
            .toList();
      } catch (_) {
        return [value];
      }
    }
    return [value];
  }

  static String? encodeAttachmentPaths(List<String> paths) =>
      paths.isEmpty ? null : jsonEncode(paths);

  static bool isRemoteUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  // ---------------------------------------------------------------------------
  // Local row -> remote payload (without server-managed fields)
  // ---------------------------------------------------------------------------

  // Bound UTF-8 payloads without leaving half a surrogate pair. SQLite keeps
  // the original text. A single oversized field rejects the whole batch.
  static String boundedText(String text, int maxBytes) {
    if (text.length * 3 <= maxBytes) return text;
    var bytes = 0, units = 0;
    for (final rune in text.runes) {
      bytes += rune <= 0x7f
          ? 1
          : rune <= 0x7ff
          ? 2
          : rune <= 0xffff
          ? 3
          : 4;
      if (bytes > maxBytes) break;
      units += rune > 0xffff ? 2 : 1;
    }
    return text.substring(0, units);
  }

  static Map<String, Object?> conversationPayload(Map<String, Object?> row) => {
    'id': row['id'],
    'title': String.fromCharCodes((row['title'] ?? '').toString().runes.take(1000)),
    'modelId': row['modelId'],
    'modelTitle': row['modelTitle'] ?? '',
    'modelImagePath': row['modelImagePath'] ?? '',
    'isStarred': _bool(row['isStarred']),
    'starredDate': _int(row['starredDate']),
    'lastMessageDate': _int(row['lastMessageDate']),
    'isArchived': _bool(row['isArchived']),
    'createdAt': _int(row['createdAt']),
    'deleted': false,
    'schema': kSyncSchemaVersion,
  };

  /// [media] are the uploaded blobs for this message's local files; [urls]
  /// are attachments that already live on the web and are synced as-is.
  static Map<String, Object?> messagePayload(
    Map<String, Object?> row, {
    required int createdAt,
    List<SyncMediaRef> media = const [],
    List<String> urls = const [],
  }) {
    var text = (row['text'] as String?) ?? '';
    final originalLength = text.length;
    text = boundedText(text, kMaxSyncedTextChars);
    final truncated = text.length != originalLength;
    return {
      'id': row['uuid'],
      'conversationId': row['conversationId'],
      'createdAt': createdAt,
      'isUser': _bool(row['isUser']),
      'text': text,
      'textTruncated': truncated,
      'model': row['model'],
      'isReported': _bool(row['isReported']),
      'includeInContext': row['includeInContext'] == null
          ? true
          : _bool(row['includeInContext']),
      'webSearchSources': row['webSearchSources'],
      'toolSteps': row['toolSteps'],
      'isIncomplete': _bool(row['isIncomplete']),
      'flowParticipant': row['flowParticipant'],
      'urls': urls,
      'media': media.map((m) => m.toMap()).toList(),
      'deleted': false,
      'schema': kSyncSchemaVersion,
    };
  }

  static Map<String, Object?> tombstone(String id, {String? conversationId}) =>
      {
        'id': id,
        'conversationId': ?conversationId,
        'deleted': true,
        'schema': kSyncSchemaVersion,
      };

  /// Stable hash of a payload. Map keys are sorted so field order never
  /// produces a spurious change.
  static String hashOf(Map<String, Object?> payload) =>
      sha1.convert(utf8.encode(_canonical(payload))).toString();

  /// Approximate stored size, used for the cloud usage counter.
  static int approximateBytes(Map<String, Object?> payload) =>
      utf8.encode(_canonical(payload)).length + 64;

  // ---------------------------------------------------------------------------
  // Remote document -> local row
  // ---------------------------------------------------------------------------

  static Map<String, Object?> conversationRowFromRemote(
    Map<String, Object?> doc,
  ) => {
    'id': doc['id'],
    'title': doc['title'] ?? '',
    'modelId': doc['modelId'],
    'modelTitle': doc['modelTitle'] ?? '',
    'modelImagePath': doc['modelImagePath'] ?? '',
    'isStarred': _bool(doc['isStarred']) ? 1 : 0,
    'starredDate': _int(doc['starredDate']),
    'lastMessageDate': _int(doc['lastMessageDate']),
    'isArchived': _bool(doc['isArchived']) ? 1 : 0,
    'createdAt': _int(doc['createdAt']),
    'updatedAt': DateTime.now().millisecondsSinceEpoch,
  };

  /// [localPaths] are the attachment paths that should end up in the row:
  /// web URLs from the document plus any media already present on disk.
  static Map<String, Object?> messageRowFromRemote(
    Map<String, Object?> doc, {
    required int idx,
    required List<String> localPaths,
  }) => {
    'uuid': doc['id'],
    'conversationId': doc['conversationId'],
    'idx': idx,
    'text': doc['text'] ?? '',
    'isUser': _bool(doc['isUser']) ? 1 : 0,
    'photoPath': encodeAttachmentPaths(localPaths),
    'isReported': _bool(doc['isReported']) ? 1 : 0,
    'model': doc['model'],
    'includeInContext': doc['includeInContext'] == false ? 0 : 1,
    'ts': _int(doc['createdAt']),
    'webSearchSources': doc['webSearchSources'],
    'toolSteps': doc['toolSteps'],
    'isIncomplete': _bool(doc['isIncomplete']) ? 1 : 0,
    'flowParticipant': doc['flowParticipant'],
  };

  static List<SyncMediaRef> mediaOf(Map<String, Object?> doc) {
    final raw = doc['media'];
    if (raw is! List) return const [];
    return raw.map(SyncMediaRef.fromMap).whereType<SyncMediaRef>().toList();
  }

  static List<String> urlsOf(Map<String, Object?> doc) {
    final raw = doc['urls'];
    if (raw is! List) return const [];
    return raw.whereType<String>().where(isRemoteUrl).toList();
  }

  // ---------------------------------------------------------------------------

  static bool _bool(Object? v) => v == true || v == 1 || v == '1';

  static int _int(Object? v) => v is num ? v.toInt() : 0;

  static String _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      return '{${keys.map((k) => '${jsonEncode(k)}:${_canonical(value[k])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonical).join(',')}]';
    return jsonEncode(value);
  }
}
