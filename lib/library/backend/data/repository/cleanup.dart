part of '../repository.dart';

extension _ModelRepositoryCleanup on ModelRepository {
  /// Removes models from the local database that are no longer present on the server.
  Future<void> _cleanupStaleModels(Set<String> validPublicIds) async {
    if (validPublicIds.isEmpty) return;

    try {
      final db = await _dbHelper.database;
      if (db == null) return;

      final downloadedModelIds =
          (await UserModels.loadDownloadedModelPaths()).keys.toSet();

      // SQLite host implementations cap bind-variable counts (999 on the
      // system SQLite shipped with older Android releases), so the valid-ID
      // list is applied in chunks.
      const int idChunkSize = 500;
      final validIds = validPublicIds.toList();

      final candidateIds = <String>{};
      for (var i = 0; i < validIds.length; i += idChunkSize) {
        final end = (i + idChunkSize < validIds.length)
            ? i + idChunkSize
            : validIds.length;
        final chunk = validIds.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');

        final chunkRows = await db.query(
          'models',
          columns: ['id'],
          where:
              "id NOT IN ($placeholders) AND id NOT LIKE 'self_%' AND id NOT LIKE 'local_%'",
          whereArgs: chunk,
        );
        for (final row in chunkRows) {
          candidateIds.add(row['id'] as String);
        }
      }

      // A row that is part of a later chunk's valid-ID list is not stale;
      // the per-chunk NOT IN query cannot know that by itself.
      final staleIds =
          candidateIds.where((id) => !validPublicIds.contains(id)).toList();
      if (staleIds.isEmpty) return;

      final allStaleModels = <Map<String, dynamic>>[];
      for (var i = 0; i < staleIds.length; i += idChunkSize) {
        final end = (i + idChunkSize < staleIds.length)
            ? i + idChunkSize
            : staleIds.length;
        final chunk = staleIds.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        allStaleModels.addAll(await db.query(
          'models',
          columns: ['id', 'raw_json'],
          where: "id IN ($placeholders)",
          whereArgs: chunk,
        ));
      }

      if (allStaleModels.isEmpty) return;

      final staleModelsToDelete = <Map<String, dynamic>>[];
      final preservedStaleIds = <String>{};

      for (final model in allStaleModels) {
        final id = model['id'] as String;
        if (downloadedModelIds.contains(id)) {
          preservedStaleIds.add(id);
        } else {
          staleModelsToDelete.add(model);
        }
      }

      await _savePreservedStaleModelIds(preservedStaleIds);

      if (staleModelsToDelete.isEmpty) {
        return;
      }

      debugPrint(
          "[ModelRepository] Found ${staleModelsToDelete.length} stale public models to clean up.");
      final staleModelIds =
          staleModelsToDelete.map((m) => m['id'] as String).toList();

      // Concurrently delete associated images from cache.
      await _deleteStaleImages(staleModelsToDelete);

      var deletedCount = 0;
      for (var i = 0; i < staleModelIds.length; i += idChunkSize) {
        final end = (i + idChunkSize < staleModelIds.length)
            ? i + idChunkSize
            : staleModelIds.length;
        final chunk = staleModelIds.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        deletedCount += await db.delete(
          'models',
          where: "id IN ($placeholders)",
          whereArgs: chunk,
        );
      }
      debugPrint(
          "[ModelRepository] Cleaned up $deletedCount stale models from database.");
    } catch (e) {
      if (e.toString().contains("SQLITE_FULL")) {
        debugPrint(
            "[ModelRepository] Disk full during cleanup. Skipping delete operation.");
        return;
      }
      debugPrint("[ModelRepository] Error during cleanup: $e");
    }
  }

  Future<void> _savePreservedStaleModelIds(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(ModelRepository._prefsKeyPreservedStaleModelIds, ids.toList());
    } catch (e) {
      debugPrint(
          "[ModelRepository] Failed to persist preserved stale model IDs: $e");
    }
  }

  Future<void> _cleanupPreservedStaleModelsThatAreNoLongerDownloaded(
      SharedPreferences prefs) async {
    final preservedIds =
        prefs.getStringList(ModelRepository._prefsKeyPreservedStaleModelIds) ?? [];
    if (preservedIds.isEmpty) return;

    try {
      final downloadedModelIds =
          (await UserModels.loadDownloadedModelPaths()).keys.toSet();
      final idsToDelete =
          preservedIds.where((id) => !downloadedModelIds.contains(id)).toList();

      if (idsToDelete.isEmpty) return;

      final db = await _dbHelper.database;
      if (db == null) return;

      final placeholders = List.filled(idsToDelete.length, '?').join(',');
      final staleModels = await db.query(
        'models',
        columns: ['id', 'raw_json'],
        where: "id IN ($placeholders)",
        whereArgs: idsToDelete,
      );

      if (staleModels.isNotEmpty) {
        await _deleteStaleImages(staleModels);
        await db.delete(
          'models',
          where: "id IN ($placeholders)",
          whereArgs: idsToDelete,
        );
      }

      final remainingIds =
          preservedIds.where((id) => downloadedModelIds.contains(id)).toList();
      await prefs.setStringList(ModelRepository._prefsKeyPreservedStaleModelIds, remainingIds);
    } catch (e) {
      debugPrint(
          "[ModelRepository] Error while cleaning preserved stale models: $e");
    }
  }

  /// Deletes cached images associated with a list of stale models.
  Future<void> _deleteStaleImages(
      List<Map<String, dynamic>> staleModels) async {
    final cachedPaths = await ModelImageCache.loadPaths();
    final List<String> idsToRemoveFromImageCache = [];

    for (final modelMap in staleModels) {
      final modelId = modelMap['id'] as String;
      Map<String, dynamic> rawJson;
      try {
        rawJson = json.decode(modelMap['raw_json'] as String);
      } catch (_) {
        continue;
      }
      final imagePath = rawJson['imagePath'] as String?;

      if (imagePath != null && !imagePath.startsWith('assets/')) {
        final fileToDeletePath = cachedPaths[modelId];
        if (fileToDeletePath != null) {
          final file = File(fileToDeletePath);
          if (await file.exists()) {
            try {
              await file.delete();
            } catch (e) {
              debugPrint(
                  "[ModelRepository] Error deleting stale image file: $e");
            }
          }
        }
        idsToRemoveFromImageCache.add(modelId);
      }
    }

    if (idsToRemoveFromImageCache.isNotEmpty) {
      await ModelImageCache.remove(idsToRemoveFromImageCache);
    }
  }
}
