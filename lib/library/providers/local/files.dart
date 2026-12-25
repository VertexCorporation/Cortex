part of '../local.dart';

extension _ModelLocalStateProviderFiles on ModelLocalStateProvider {
  //================================================================================
  // Private Logic & State Management
  //================================================================================

  Future<void> _initializeDependencies() async {
    if (kIsWeb) {
      // The browser has no app-support directory and model downloads are not
      // supported on web: file paths intentionally stay empty so all file
      // probing short-circuits. System info still loads for compatibility
      // badges.
      if (_systemInfo == null) {
        _systemInfo = await SystemInfoProvider.fetchSystemInfo();
        _publishChanges();
      }
      return;
    }

    if (_filesDirectoryPath.isEmpty) {
      if (Platform.isAndroid) {
        final dir = await getExternalStorageDirectory();
        final supportDir = await getApplicationSupportDirectory();

        _filesDirectoryPath = dir?.path ?? supportDir.path;

        _oldFilesDirectoryPath = supportDir.path;
      } else {
        _filesDirectoryPath = (await getApplicationSupportDirectory()).path;
        _oldFilesDirectoryPath = _filesDirectoryPath;
      }
    }

    if (_systemInfo == null) {
      _systemInfo = await SystemInfoProvider.fetchSystemInfo();
      _publishChanges();
    }
  }

  Future<void> _refreshStateAfterFileChange() async {
    if (_filesDirectoryPath.isEmpty) await _initializeDependencies();

    final scan = ++_scan;
    // Build the list: include both top-level models AND their variants.
    final List<Map<String, dynamic>> allToCheck = [];
    for (final model in _currentModels) {
      allToCheck.add(model.toMap());
      // For offline series, also check each variant's download state.
      if (!model.isServerSide && (model.variants?.isNotEmpty ?? false)) {
        for (final entry in model.variants!.entries) {
          if (entry.value is Map<String, dynamic>) {
            allToCheck.add({
              ...entry.value as Map<String, dynamic>,
              'id': entry.key,
              'type': 'offline',
            });
          }
        }
      }
    }

    final newDownloadStates = await ModelsBackendUtils.collectFileStates(
        allToCheck, _filesDirectoryPath);

    if (scan != _scan || _disposed) return;
    final combinedStates = newDownloadStates;
    bool hasChanged = !mapEquals(_downloadCompleted, combinedStates);
    if (hasChanged) {
      // CRITICAL FIX: Do NOT replace the map reference. The
      // ModelDownloadController holds a direct reference to this same map
      // object. If we reassign _downloadCompleted to a new map, the
      // controller's reference becomes a stale orphan and any writes it
      // makes (e.g. downloadCompleted[id] = true) are silently lost.
      _downloadCompleted.clear();
      _downloadCompleted.addAll(combinedStates);
    }

    // Update download managers for all tracked IDs.
    for (var item in allToCheck) {
      final id = item['id'] as String;
      final newState = combinedStates[id] ?? false;
      final oldState = _downloadManagers[id]?.isDownloaded ?? !newState;
      if (newState != oldState) {
        _downloadManagers
            .putIfAbsent(id, () => DownloadManager())
            .setDownloaded(newState);
        hasChanged = true;
      }
    }

    if (hasChanged) {
      CacheService.invalidate(CacheKey.filteredModels);
      debugPrint(
          "[ModelLocalStateProvider] Download state changed. Invalidated filtered models cache.");
      _publishChanges();
    }
  }

  Future<void> _updateFileStatesInBackground(List<ModelEntity> models) async {
    if (_filesDirectoryPath.isEmpty) {
      debugPrint(
          "[ModelLocalStateProvider] Files directory path not initialized. Aborting state update.");
      return;
    }

    final token = RootIsolateToken.instance!;
    final scan = ++_scan;
    final processedData = await compute(_processModelStatesInBackground, {
      'models': models.map((e) => e.toMap()).toList(),
      'filesDirectoryPath': _filesDirectoryPath,
      'token': token,
    });

    if (_disposed || scan != _scan) return;
    // CRITICAL FIX: Preserve the map reference for ModelDownloadController.
    // See _refreshStateAfterFileChange for the full explanation.
    _downloadCompleted.clear();
    _downloadCompleted.addAll(processedData.downloadCompleted);

    // Collect all IDs we need managers for: model IDs + their variant IDs.
    final Set<String> allManagedIds = {};
    for (final model in models) {
      allManagedIds.add(model.id);
      // For offline series, also create managers for each variant.
      if (!model.isServerSide && (model.variants?.isNotEmpty ?? false)) {
        for (final variantId in model.variants!.keys) {
          allManagedIds.add(variantId);
        }
      }
    }

    _downloadManagers.removeWhere((id, _) => !allManagedIds.contains(id));
    for (final id in allManagedIds) {
      _downloadManagers
          .putIfAbsent(id, () => DownloadManager())
          .setDownloaded(_downloadCompleted[id] ?? false);
    }

    await _dl.checkDownloadingStates(
      models: models,
      groundTruthDownloadStates: _downloadCompleted,
      isFreshStart: _firstScan,
    );
    _firstScan = false;
    if (!_disposed && scan == _scan) _publishChanges();
  }

  void _onDownloadedModelsChanged() {
    debugPrint(
        "[ModelLocalStateProvider] Downloaded models changed. Refreshing state.");
    _updateFileStatesInBackground(_currentModels);
  }

  //================================================================================
  // Private Helpers & Dialogs
  //================================================================================

  String? _getTitleById(String id) {
    try {
      return _currentModels.firstWhere((m) => m.id == id).displayTitle;
    } catch (e) {
      // If not a top-level model, search inside variants of offline series.
      for (final model in _currentModels) {
        if (model.variants?.containsKey(id) == true) {
          final variantData = model.variants![id];
          if (variantData is Map<String, dynamic>) {
            return variantData['title'] as String? ?? id;
          }
        }
      }
      return null;
    }
  }

  /// Finds a model's size by its ID: first checks top-level models, then variants.
  double? _findSizeById(String id) {
    // 1. Direct match in top-level models
    try {
      final model = _currentModels.firstWhere((m) => m.id == id);
      return model.size?.toDouble();
    } catch (_) {
      // Not a top-level model
    }
    // 2. Search inside variants
    for (final model in _currentModels) {
      if (model.variants?.containsKey(id) == true) {
        final variantData = model.variants![id];
        if (variantData is Map<String, dynamic>) {
          final sizeVal = int.tryParse(variantData['size']?.toString() ?? '');
          return sizeVal?.toDouble();
        }
      }
    }
    return null;
  }
}
