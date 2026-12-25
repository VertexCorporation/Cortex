part of '../session.dart';

extension _ChatSessionProviderRestoration on ChatSessionProvider {
  bool _isOfflineModelAvailableById(String id) {
    final localState = _localStateProvider;
    if (localState == null || !_hasResolvedLocalModelState) {
      // Local file state is still booting. Defer the final decision so a
      // valid saved offline selection does not briefly get overwritten.
      return true;
    }

    if (localState.downloadCompleted[id] == true) {
      return true;
    }

    final path = localState.getFilePathById(id);
    return localState.isModelOnDisk(path);
  }

  void _restorationRemoveDownloadedModel(String id) {
    _localStateProvider?.removeDownloadedModel(id);
  }

  bool _canUseRestoredModel(ModelEntity entity) {
    if (entity.id == 'cortex/auto' || entity.id == 'dynamic') return true;
    if (entity.isServerSide) return true;

    final variants = entity.variants;
    if (variants != null && variants.isNotEmpty) {
      return variants.keys.any(_isOfflineModelAvailableById);
    }

    return _isOfflineModelAvailableById(entity.id);
  }

  Future<ModelEntity> _resolveRestorableModelEntity(
    String savedId,
    String langCode,
  ) async {
    final entity =
        _modelService.getPreciseModelData(savedId, langCode: langCode);

    final variants = entity.variants;
    if (entity.isServerSide || variants == null || variants.isEmpty) {
      return entity;
    }

    final candidateIds = <String>[];
    final lastUsedId = await Variants.getLastSelectedVariant(entity.id);
    if (lastUsedId.isNotEmpty && variants.containsKey(lastUsedId)) {
      candidateIds.add(lastUsedId);
    }
    candidateIds.addAll(variants.keys.where((id) => id != lastUsedId));

    for (final candidateId in candidateIds) {
      if (_isOfflineModelAvailableById(candidateId)) {
        return _modelService.getPreciseModelData(
          candidateId,
          langCode: langCode,
        );
      }
    }

    return entity;
  }

  Future<void> _reconcileSelectedModelAvailability() async {
    final model = _selectedModel;
    if (model == null || model.isServerSide || !_hasResolvedLocalModelState) {
      return;
    }

    final langCode = _currentLocale.languageCode;
    final resolved = await _resolveRestorableModelEntity(model.id, langCode);

    if (!_canUseRestoredModel(resolved)) {
      debugPrint(
          "[ChatSessionProvider] Saved offline model '${model.id}' is no longer available. Falling back to Dynamic Chat.");
      startDynamicConversation(savePreference: true);
      return;
    }

    if (resolved.id != model.id) {
      selectModel(resolved, savePreference: true);
    }
  }
}
