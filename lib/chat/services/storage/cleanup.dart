part of '../storage.dart';

Future<bool> _cleanupDeleteConversation(String id) async {
  try {
    final mediaPaths = await ChatStorageService.getMediaPathsForConversation(id);
    final db = await DbHelper().db;
    await db.transaction((txn) async {
      await txn.delete('messages', where: 'conversationId = ?', whereArgs: [id]);
      await txn.delete('conversations', where: 'id = ?', whereArgs: [id]);
    });
    await _deleteMediaFiles(mediaPaths);

    CacheService.invalidateConversationCache();
    CacheService.invalidate(CacheKey.recentModels);

    AppDataState().markUserDataAsChanged();
    return true;
  } catch (e) {
    _handleDiskError(e, 'deleteConversation');
    return false;
  }
}

Future<void> _cleanupDeleteConversationsForModel(String modelId) async {
  try {
    final db = await DbHelper().db;
    final List<Map<String, dynamic>> convsToDelete = await db.query(
      'conversations',
      columns: ['id'],
      where: 'modelId = ?',
      whereArgs: [modelId],
    );

    if (convsToDelete.isEmpty) {
      return;
    }

    final List<String> convIds = convsToDelete
        .map((row) => row['id'] as String)
        .toList();

    for (final cid in convIds) {
      final mediaPaths = await ChatStorageService.getMediaPathsForConversation(cid);
      await _deleteMediaFiles(mediaPaths);
    }

    await db.transaction((txn) async {
      final placeholders = List.filled(convIds.length, '?').join(',');
      await txn.delete(
        'messages',
        where: 'conversationId IN ($placeholders)',
        whereArgs: convIds,
      );
      await txn.delete(
        'conversations',
        where: 'id IN ($placeholders)',
        whereArgs: convIds,
      );
    });
    CacheService.invalidateConversationCache();
    CacheService.invalidate(CacheKey.recentModels);

    AppDataState().markUserDataAsChanged();
  } catch (e) {
    _handleDiskError(e, 'deleteConversationsForModel');
  }
}

Future<void> _cleanupSetStarred(String id, bool starred) async {
  try {
    final db = await DbHelper().db;
    await db.update(
      'conversations',
      {
        'isStarred': starred ? 1 : 0,
        'starredDate': starred
            ? DateTime.now().millisecondsSinceEpoch
            : 0, // Save date or 0
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    AppDataState().markUserDataAsChanged();
  } catch (e) {
    _handleDiskError(e, 'setStarred');
  }
}

Future<String?> _cleanupRenameConversation(
  String id,
  String newTitle, {
  String source = 'unknown',
  String? expectedCurrentTitle,
}) async {
  if (isFluxId(id)) return null;
  final trimmedTitle = newTitle.trim();
  if (id.trim().isEmpty || trimmedTitle.isEmpty) {
    debugPrint(
      "[ChatStorage.rename] Skipped empty rename. source=$source id='$id' titleLength=${trimmedTitle.length}",
    );
    return null;
  }

  try {
    final db = await DbHelper().db;
    // The compare-and-set also protects manual renames from late AI results.
    final affectedRows = await db.update(
      'conversations',
      {'title': trimmedTitle},
      where: expectedCurrentTitle == null ? 'id = ?' : 'id = ? AND title = ?',
      whereArgs: expectedCurrentTitle == null
          ? <Object?>[id]
          : <Object?>[id, expectedCurrentTitle],
    );
    final updatedTitle = affectedRows > 0 ? trimmedTitle : null;
    debugPrint(
      "[ChatStorage.rename] source=$source id=$id updated=${updatedTitle != null} expected=${expectedCurrentTitle != null}",
    );

    if (updatedTitle == null) return null;

    AppDataState().markUserDataAsChanged();
    ChatStorageService._titleController.add({"id": id, "title": updatedTitle});
    return updatedTitle;
  } catch (e) {
    _handleDiskError(e, 'renameConversation');
    return null;
  }
}

Future<String?> _cleanupGetConversationTitle(String id) async {
  try {
    final db = await DbHelper().db;
    final results = await db.query(
      'conversations',
      columns: ['title'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (results.isNotEmpty) {
      return results.first['title'] as String?;
    }
    return null;
  } catch (e) {
    _handleDiskError(e, 'getConversationTitle');
    return null;
  }
}

Future<void> _cleanupDeleteAllConversations() async {
  try {
    final db = await DbHelper().db;
    debugPrint(
      "[ChatStorage] Deleting all conversations, messages, and recent models history.",
    );

    // Delete all media files first
    final rows = await db.query(
      'messages',
      columns: ['photoPath'],
      where: 'photoPath IS NOT NULL AND length(photoPath) > 0',
    );
    final allMediaPaths = rows
        .map((r) => r['photoPath'] as String)
        .where((p) => p.isNotEmpty)
        .toList();
    await _deleteMediaFiles(allMediaPaths);

    await db.transaction((txn) async {
      await txn.delete('messages');
      await txn.delete('conversations');
      await txn.delete('recent_models');
    });

    debugPrint("[ChatStorage] All chat data successfully deleted.");

    CacheService.invalidateConversationCache();
    CacheService.invalidate(CacheKey.recentModels);

    AppDataState().markUserDataAsChanged();
    ChatStorageService._conversationResetController.add(null);

    await DbHelper().optimizeDatabase();
  } catch (e) {
    _handleDiskError(e, 'deleteAllConversations');
  }
}

Future<bool> _cleanupHasAnyConversations() async {
  final db = await DbHelper().db;
  final count = Sqflite.firstIntValue(
    await db.rawQuery('SELECT COUNT(*) FROM conversations'),
  );
  return count != null && count > 0;
}

void _handleDiskError(Object e, String operationName) {
  if (e.toString().contains("SQLITE_FULL") ||
      e.toString().contains("database or disk is full")) {
    debugPrint(
      "[ChatStorage] CRITICAL: Device storage is full. '$operationName' failed. Data was NOT saved to prevent crash.",
    );
  } else if (kIsWeb) {
    debugPrint(
      "[ChatStorage] Web platform ignored unsupported database write for: '$operationName'.",
    );
  } else {
    // Best-effort persistence: these writes are fire-and-forget from the
    // conversation provider (upsertMessage is intentionally unawaited), so
    // rethrowing here would surface as an UNHANDLED async exception for
    // any transient DB error (locked DB, missing path, plugin missing in
    // tests) even though nothing upstream can recover from it.
    debugPrint(
      "[ChatStorage] Unexpected error in '$operationName': $e — write skipped (best-effort persistence).",
    );
  }
}

Future<void> _deleteMediaFiles(List<String> rawPaths) async {
  for (final raw in rawPaths) {
    if (raw.isEmpty) continue;

    List<String> paths;
    if (raw.startsWith('[')) {
      try {
        paths = (jsonDecode(raw) as List).cast<String>();
      } catch (_) {
        paths = [raw];
      }
    } else {
      paths = [raw];
    }

    for (final path in paths) {
      if (path.isEmpty || path.startsWith('http')) continue;
      try {
        await MediaVault.remove(path);
      } catch (e) {
        debugPrint("[ChatStorage] Error deleting media file");
      }
    }
  }
}
