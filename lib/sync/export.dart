import 'package:cortex/chat/flux.dart';
// lib/sync/export.dart
//
// "Export data": every chat of the signed-in account as JSON, plus the local
// media files it references, in one zip the user can share or save.

import 'package:cortex/security/media_vault.dart';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../chat/services/database.dart';
import 'codec.dart';

class ChatExportService {
  const ChatExportService._();

  /// Builds the archive and returns its path (in the temporary directory).
  static Future<String> exportAll({
    required String? owner,
    required bool Function() active,
    bool includeMedia = true,
  }) async {
    final db = await DbHelper().db;
    if (!active() || DbHelper().accountId != owner) {
      throw StateError('Account changed');
    }
    final conversations = await db.query(
      'conversations',
      where: 'ownerUid IS ?',
      whereArgs: [owner],
      orderBy: 'COALESCE(createdAt, lastMessageDate, 0)',
    );
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final zipPath = p.join(tmp.path, 'cortex-export-$stamp.zip');

    final encoder = ZipFileEncoder();
    encoder.create(zipPath);
    try {
      final mediaNames = <String, String>{};
      final out = <Map<String, Object?>>[];

      for (final c in conversations) {
        if (!active()) throw StateError('Account changed');
        final id = c['id'] as String;
        if (isFluxId(id)) continue;
        final messages = await db.rawQuery(
          '''
        SELECT m.*, mm.createdAt AS metaCreatedAt FROM messages m
        LEFT JOIN message_meta mm ON mm.uuid = m.uuid
        WHERE m.conversationId = ? ORDER BY m.idx
      ''',
          [id],
        );
        final exported = <Map<String, Object?>>[];
        for (final m in messages) {
          final attachments = <String>[];
          for (final path in SyncCodec.decodeAttachmentPaths(m['photoPath'])) {
            if (SyncCodec.isRemoteUrl(path) || !includeMedia) {
              attachments.add(path);
              continue;
            }
            if (!active()) throw StateError('Account changed');
            final file = await MediaVault.open(File(path), expected: owner ?? '');
            if (!await file.exists()) continue;
            var name = mediaNames[path];
            if (name == null) {
              name = 'media/${mediaNames.length + 1}_${p.basename(path)}';
              mediaNames[path] = name;
              await _call(() => (encoder as dynamic).addFile(file, name));
            }
            attachments.add(name);
          }
          exported.add({
            'id': m['uuid'],
            'createdAt': _iso(m['metaCreatedAt'] ?? m['ts']),
            'role': m['isUser'] == 1 ? 'user' : 'assistant',
            'model': m['model'],
            'text': m['text'],
            if (attachments.isNotEmpty) 'attachments': attachments,
            if (m['webSearchSources'] != null)
              'webSearchSources': _tryJson(m['webSearchSources']),
          });
        }
        out.add({
          'id': id,
          'title': c['title'],
          'model': c['modelTitle'] ?? c['modelId'],
          'createdAt': _iso(c['createdAt']),
          'lastMessageAt': _iso(c['lastMessageDate']),
          'starred': c['isStarred'] == 1,
          'archived': c['isArchived'] == 1,
          'messages': exported,
        });
      }

      final json = const JsonEncoder.withIndent('  ').convert({
        'format': 'cortex-chat-export',
        'version': 1,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'conversations': out,
      });
      final bytes = utf8.encode(json);
      await _call(
        () => (encoder as dynamic).addArchiveFile(
          ArchiveFile('chats.json', bytes.length, bytes),
        ),
      );
    } finally {
      await _call(() => (encoder as dynamic).close());
      if (!active()) await File(zipPath).delete();
    }
    if (!active()) throw StateError('Account changed');
    return zipPath;
  }

  // `archive` changed several ZipFileEncoder methods from void to Future
  // between minor versions; call dynamically and await only when needed.
  static Future<void> _call(Object? Function() op) async {
    final result = op();
    if (result is Future) await result;
  }

  static String? _iso(Object? ms) {
    if (ms is! num || ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms.toInt())
        .toUtc()
        .toIso8601String();
  }

  static Object? _tryJson(Object? raw) {
    if (raw is! String) return raw;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }
}
