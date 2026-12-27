part of '../session.dart';

extension _ChatSessionProviderModelSelection on ChatSessionProvider {
  void _initializeWithStub(String modelId, String title) {
    if (modelId == 'cortex/auto' || modelId == 'dynamic') {
      startDynamicConversation(savePreference: false);
    } else {
      debugPrint(
          "[ChatSessionProvider] Initialization fallback. Storing pending ID: $modelId");

      // [FIX] Ensure title is never empty for the stub
      String effectiveTitle = title;
      if (effectiveTitle.isEmpty) {
        if (modelId == 'cortex/auto') {
          effectiveTitle = 'Cortex';
        } else {
          effectiveTitle = ModelDataUtils.formatModelName(modelId);
        }
      }

      // Store for later resolution when catalog loads
      _pendingModelId = modelId;

      // Create stub with valid title if cached, otherwise empty
      final stubEntity = ModelEntity(
        id: modelId,
        displayTitle: effectiveTitle,
        producer: 'Vertex',
        displaySummary: '',
        displayDescription: '',
        type: 'online',
        source: 'openrouter',
        category: 'general',
        tier: 'free',
        modalities: {'text': true},
        outputs: {'text': true},
        isFullyLocalized: true,
        toolUse: false,
      );
      selectModel(stubEntity, savePreference: false);
    }
  }

  void _onModelServiceUpdate() {
    // Debug log to trace service updates
    // debugPrint("[ChatSessionProvider] _onModelServiceUpdate. isLoading: ${_modelService.isLoading}, pendingId: $_pendingModelId");

    // If models are loaded and we have a pending ID, try to resolve it
    if (!_modelService.isLoading && _pendingModelId != null) {
      unawaited(refreshModelAfterCatalogLoad());
    }
  }

  Future<void> _modelRefreshModelAfterCatalogLoad() async {
    if (_pendingModelId == null) return;

    final pendingId = _pendingModelId!;
    debugPrint(
        "[ChatSessionProvider] refreshModelAfterCatalogLoad: Attempting to resolve pending ID: $pendingId");

    final langCode = _currentLocale.languageCode;
    try {
      // Check if service actually has data now
      if (_modelService.getCachedModelsSync().isEmpty) {
        debugPrint(
            "[ChatSessionProvider] refreshModelAfterCatalogLoad: Service cache still empty. Aborting.");
        return;
      }

      if (!_modelService.hasModelInCache(pendingId)) {
        debugPrint(
            "[ChatSessionProvider] Pending model '$pendingId' no longer exists. Falling back to dynamic.");
        _pendingModelId = null;
        startDynamicConversation(savePreference: true);
        return;
      }

      final entity = await _resolveRestorableModelEntity(pendingId, langCode);

      // Clear pending ID first so selectModel doesn't get confused or we don't retry unnecessarily
      _pendingModelId = null;

      if (!_canUseRestoredModel(entity)) {
        debugPrint(
            "[ChatSessionProvider] Pending model '$pendingId' is unavailable on this device. Falling back to dynamic.");
        startDynamicConversation(savePreference: true);
        return;
      }

      selectModel(entity, savePreference: false);
      debugPrint(
          "[ChatSessionProvider] Successfully resolved pending model: ${entity.displayTitle}");
    } catch (e) {
      debugPrint(
          "[ChatSessionProvider] Failed to resolve pending model: $pendingId. Error: $e");
      _pendingModelId = null;
      startDynamicConversation(savePreference: true);
    }
  }

  void _modelSetLocale(Locale locale) {
    _currentLocale = locale;
  }

  void _modelSetFluxMode(bool value) {
    _isFluxMode = value;
    _publishChanges();
  }

  void _modelSelectModel(ModelEntity entity, {bool savePreference = true}) {
    final bool isSameModel = _selectedModel?.id == entity.id;
    _isExitingChat = false;
    _selectedModel = entity;

    if (!entity.isServerSide && !isSameModel) {
      _isLocalModelLoaded = false;
    }

    final bool shouldSave = savePreference &&
        entity.category != 'roleplay' &&
        entity.category != 'self';

    if (shouldSave) {
      _savePreference(entity.id, entity.displayTitle);
    }

    _publishChanges();
  }

  Future<void> _modelInitializeDefaultSession([bool Function()? active]) async {
    final prefs = await _sharedPrefs;
    if (active != null && !active()) return;
    String savedId = prefs.getString(ChatSessionProvider._prefDefaultModelKey) ?? 'cortex/auto';
    final langCode = _currentLocale.languageCode;
    try {
      final bool isCacheEmpty = _modelService.getCachedModelsSync().isEmpty;

      // If cache is empty, we must wait for catalog to load before making a final decision.
      if (isCacheEmpty) {
        String savedTitle = 'Cortex';
        _initializeWithStub(savedId, savedTitle);
        return;
      }

      // Check internet explicitly for offline fallback
      final hasInternet = await InternetConnection().hasInternetAccess;
      if (active != null && !active()) return;
      if (!hasInternet) {
        // Find if we have any downloaded offline models
        final allCachedModels = _modelService.getCachedModelsSync();
        final offlineModels = allCachedModels.where((m) => m.type == 'offline');
        final downloadedOfflineModels = offlineModels.where((m) {
          final provider = _localStateProvider;
          if (provider == null) return false;
          final path = provider.getFilePathById(m.id);
          return provider.isModelOnDisk(path);
        }).toList();

        if (downloadedOfflineModels.isNotEmpty) {
          // If the user's saved model is NOT one of the downloaded offline models, override it
          final isSavedModelDownloadedOffline =
              downloadedOfflineModels.any((m) => m.id == savedId);
          if (!isSavedModelDownloadedOffline) {
            savedId = downloadedOfflineModels.first.id;
          }
        }
      }

      if (!_modelService.hasModelInCache(savedId)) {
        startDynamicConversation(savePreference: true);
        return;
      }

      final entity = await _resolveRestorableModelEntity(savedId, langCode);
      if (active != null && !active()) return;
      if (!_canUseRestoredModel(entity)) {
        startDynamicConversation(savePreference: true);
        return;
      }
      selectModel(entity, savePreference: false);
    } catch (e) {
      if (active != null && !active()) return;
      startDynamicConversation(savePreference: true);
    }
  }

  void _modelStartDynamicConversation({bool savePreference = true}) {
    _isExitingChat = false;
    _selectedModel = null;
    _isLocalModelLoaded = false;

    if (savePreference) {
      _savePreference('cortex/auto', '');
    }

    _publishChanges();
  }

  void _modelUpdateActiveModelVariant(String newModelId,
      {bool savePreference = true}) {
    final langCode = _currentLocale.languageCode;
    _selectedModel =
        _modelService.getPreciseModelData(newModelId, langCode: langCode);

    final bool shouldSave = savePreference &&
        _selectedModel?.category != 'roleplay' &&
        _selectedModel?.category != 'self';

    if (shouldSave) {
      _savePreference(newModelId, _selectedModel!.displayTitle);
    }

    _publishChanges();
  }

  Future<void> _savePreference(String id, String title) async {
    try {
      final prefs = await _sharedPrefs;
      await prefs.setString(ChatSessionProvider._prefDefaultModelKey, id);
      await prefs.setString('${ChatSessionProvider._prefDefaultModelKey}_title', title);
    } catch (e) {
      debugPrint("Failed to save model preference: $e");
    }
  }

  void _modelConfigureForStandardChat({
    required ModelEntity model,
    required bool isPremium,
  }) {
    selectModel(model, savePreference: false);
  }
}
