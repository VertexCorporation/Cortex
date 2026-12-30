part of '../service.dart';

extension _ModelServiceCache on ModelService {
  void _ensureLookups() {
    if (!_lookupsDirty) return;
    for (final model in _cachedEntities ?? const <ModelEntity>[]) {
      // Preserve the existing first-match and exact-ID precedence rules.
      _modelsById.putIfAbsent(model.id, () => model);
      for (final id in model.variants?.keys ?? const <String>[]) {
        _variantParents.putIfAbsent(id, () => model);
      }
    }
    _lookupsDirty = false;
  }

  bool _imageFileExists(String path) {
    // dart:io File is unavailable on web; only asset/network paths apply there.
    if (kIsWeb) return false;
    if (_imageFileChecks.isEmpty) {
      // Coalesce repeated lookups within this synchronous render/build only.
      // Do not keep stale existence results across later event-loop turns.
      scheduleMicrotask(_imageFileChecks.clear);
    }
    return _imageFileChecks.putIfAbsent(path, () => File(path).existsSync());
  }

  Future<List<ModelEntity>?> _getModelsInternal(
      {required String langCode}) async {
    const String logPrefix = "[ModelService.getModels]";
    final normalizedLangCode = _normalizeLangCode(langCode);

    _isLoading = true;
    _hasError = false; // Reset error state on new attempt
    _publishChanges(); // Notify UI that loading started

    try {
      if (_cachedEntities != null &&
          _cachedEntities!.isNotEmpty &&
          _cachedEntitiesLangCode == normalizedLangCode) {
        return _cachedEntities;
      }

      debugPrint(
          "$logPrefix: Invalidated in-memory image path cache to prepare for full refresh.");

      debugPrint("$logPrefix: Fetching raw models from repository.");
      final rawModels = await _repository.getAllModels(
        langCode: langCode,
        localAssetMap: ModelDefaults.localAssetImageMap,
      );

      // --- Handle Empty List as Error ---
      if (rawModels == null || rawModels.isEmpty) {
        debugPrint(
            "$logPrefix: Repository returned null or empty list. Marking as Error.");
        _hasError = true;
        return null;
      }

      final finalEntities =
          await _buildEntitiesFromRawAsync(rawModels, normalizedLangCode);

      // Final check: if processing resulted in 0 entities, flag error.
      if (finalEntities.isEmpty) {
        _hasError = true;
        return null;
      }

      _cachedEntities = finalEntities;
      _invalidateLookups();
      _cachedEntitiesLangCode = normalizedLangCode;
      debugPrint(
          "$logPrefix: Caching ${finalEntities.length} ENRICHED model entities.");
      unawaited(_validateAndAssignDefaultBaseModels());

      return _cachedEntities;
    } catch (e, s) {
      debugPrint("$logPrefix: Exception caught: $e\n$s");
      _hasError = true; // Mark error on exception
      return null;
    } finally {
      _isLoading = false;
      _publishChanges(); // Ensure UI rebuilds to show either list or error
    }
  }

  /// Validates that character models have a valid `baseModelId` and assigns a
  /// default if one is missing or invalid. This is now part of the business logic.
  Future<void> _validateAndAssignDefaultBaseModels() async {
    final allModelsInCache = _cachedEntities?.map((e) => e.toMap()).toList();
    if (allModelsInCache == null || allModelsInCache.isEmpty) return;

    final defaultBaseModelId = findDefaultBaseModel(allModelsInCache);
    if (defaultBaseModelId == null) {
      debugPrint(
          "[ModelService] CRITICAL: No suitable default online model found. Aborting base model validation.");
      return;
    }

    final allOnlineVariantIds = <String>{};
    final allModels = List<ModelEntity>.from(getCachedModelsSync());
    for (final model in allModels.where((m) => m.type == 'online')) {
      if (model.variants != null && model.variants!.isNotEmpty) {
        allOnlineVariantIds.addAll(model.variants!.keys);
      } else {
        allOnlineVariantIds.add(model.id);
      }
    }
    allOnlineVariantIds.add('cortex/auto');

    for (final model in allModels) {
      if (model.id == 'cortex/auto' || model.id == 'cortex/roleplay') continue;
      if (model.category == 'roleplay' || model.category == 'self') {
        String? currentBaseId = model.baseModelId;
        bool requiresRepair = (currentBaseId == null ||
            currentBaseId.isEmpty ||
            !allOnlineVariantIds.contains(currentBaseId));

        if (requiresRepair) {
          debugPrint(
              "[ModelService] Repairing base model for '${model.id}' to '$defaultBaseModelId'.");
          await updateBaseModel(model.id, defaultBaseModelId);
        }
      }
    }
  }

  Future<List<ModelEntity>> _buildEntitiesFromRawAsync(
    List<Map<String, dynamic>> rawModels,
    String langCode,
  ) async {
    rawModels = ModelDefaults.normalizeModelFamilies(rawModels);
    var finalEntities = await const AdaptiveBatcher()
        .map<Map<String, dynamic>, ModelEntity>(rawModels, (rawMap, _) {
          final entity = ModelEntity.fromMap(rawMap, langCode);
          return entity.copyWith(imagePath: getModelImagePath(entity));
        });

    const int minOfflineSizeMb = 1;
    const int maxOfflineRamMb = 32000;
    const int maxOfflineSizeMb = 1024 * 1024; // 1 TB in MB

    finalEntities = finalEntities
        .map((model) => ModelService.normalizeOfflineModelForCatalog(
              model,
              minOfflineSizeMb: minOfflineSizeMb,
              maxOfflineRamMb: maxOfflineRamMb,
              maxOfflineSizeMb: maxOfflineSizeMb,
            ))
        .whereType<ModelEntity>()
        .toList();

    final offlineModels =
        finalEntities.where((m) => m.type == 'offline').toList();
    final otherModels =
        finalEntities.where((m) => m.type != 'offline').toList();
    otherModels.sort((a, b) =>
        a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()));
    offlineModels.sort((a, b) {
      final sizeA = a.size ?? 99999;
      final sizeB = b.size ?? 99999;
      final sizeComparison = sizeA.compareTo(sizeB);
      if (sizeComparison != 0) return sizeComparison;
      final ramA = a.ram ?? 99999;
      final ramB = b.ram ?? 99999;
      final ramComparison = ramA.compareTo(ramB);
      if (ramComparison != 0) return ramComparison;
      return a.displayTitle
          .toLowerCase()
          .compareTo(b.displayTitle.toLowerCase());
    });
    finalEntities = [...otherModels, ...offlineModels];
    return finalEntities;
  }

  List<ModelEntity> _buildEntitiesFromRaw(
    List<Map<String, dynamic>> rawModels,
    String langCode,
  ) {
    rawModels = ModelDefaults.normalizeModelFamilies(rawModels);
    var finalEntities = <ModelEntity>[];
    for (int i = 0; i < rawModels.length; i++) {
      final rawMap = rawModels[i];
      final tempEntity = ModelEntity.fromMap(rawMap, langCode);
      final resolvedPath = getModelImagePath(tempEntity);
      finalEntities.add(tempEntity.copyWith(imagePath: resolvedPath));
    }

    const int minOfflineSizeMb = 1;
    const int maxOfflineRamMb = 32000;
    const int maxOfflineSizeMb = 1024 * 1024; // 1 TB in MB

    finalEntities = finalEntities
        .map((model) => ModelService.normalizeOfflineModelForCatalog(
              model,
              minOfflineSizeMb: minOfflineSizeMb,
              maxOfflineRamMb: maxOfflineRamMb,
              maxOfflineSizeMb: maxOfflineSizeMb,
            ))
        .whereType<ModelEntity>()
        .toList();

    final offlineModels =
        finalEntities.where((m) => m.type == 'offline').toList();
    final otherModels =
        finalEntities.where((m) => m.type != 'offline').toList();
    otherModels.sort((a, b) =>
        a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()));
    offlineModels.sort((a, b) {
      final sizeA = a.size ?? 99999;
      final sizeB = b.size ?? 99999;
      final sizeComparison = sizeA.compareTo(sizeB);
      if (sizeComparison != 0) return sizeComparison;
      final ramA = a.ram ?? 99999;
      final ramB = b.ram ?? 99999;
      final ramComparison = ramA.compareTo(ramB);
      if (ramComparison != 0) return ramComparison;
      return a.displayTitle
          .toLowerCase()
          .compareTo(b.displayTitle.toLowerCase());
    });
    finalEntities = [...otherModels, ...offlineModels];
    return finalEntities;
  }

  void _ensureCachedLanguage(String langCode) {
    final normalizedLangCode = _normalizeLangCode(langCode);
    if (_cachedEntitiesLangCode == normalizedLangCode) return;

    final rawModels = _repository.rawModelsCache;
    if (rawModels == null || rawModels.isEmpty) return;

    _cachedEntities = _buildEntitiesFromRaw(rawModels, normalizedLangCode);
    _invalidateLookups();
    _cachedEntitiesLangCode = normalizedLangCode;
  }
}
