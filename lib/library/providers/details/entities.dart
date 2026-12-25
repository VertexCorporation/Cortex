part of '../details.dart';

extension _ModelDetailProviderEntities on ModelDetailProvider {
  /// Reactive listener for user subscription status changes.
  void _onUserStatusChanged() {
    if (_isDisposed) return;
    final newSubscriptionStatus = _userProvider.subscription.isActive;
    if (_isUserSubscribed != newSubscriptionStatus) {
      _isUserSubscribed = newSubscriptionStatus;
      dev.log(
          "[ModelDetailProvider] User subscription status changed to: $_isUserSubscribed",
          name: 'ModelDetail');
      _publishChanges();
    }
  }

  void _processData(AppLocalizations localizations) {
    if (_mainModel == null) return;
    final langCode = localizations.localeName;

    _updateSourceEntities(langCode);

    displayTitle = _mainModel!.displayTitle;
    displayImagePath = _mainModel!.imagePath ?? 'assets/icons/self.svg';
    displayProducer = _mainModel!.producer == '_USER_'
        ? localizations.you
        : _mainModel!.producer;

    _updateComputedDisplayStrings(localizations);
    parsedFeatures = _parseFeaturesData();
  }

  void _updateSourceEntities(String langCode) {
    if (_mainModel == null) return;

    if (isCharacterModel) {
      if (selectedBaseModelId != null && selectedBaseModelId!.isNotEmpty) {
        try {
          selectedBaseModel = _modelService.getPreciseModelData(
            selectedBaseModelId!,
            langCode: langCode,
          );
        } catch (_) {
          selectedBaseModel = null;
        }
      } else {
        selectedBaseModel = null;
      }

      _currentCapabilitiesSource = selectedBaseModel ?? _mainModel;
    } else if (isOfflineSeries) {
      // Offline series: resolve the selected variant from the variants map.
      if (selectedVariantName != null && selectedVariantName!.isNotEmpty) {
        final variantData = _mainModel!.variants?[selectedVariantName];
        if (variantData is Map<String, dynamic>) {
          final mergedMap = {
            ..._mainModel!.toMap(),
            ...variantData,
            'id': variantData['id'] ?? selectedVariantName,
            'title': variantData['title'] ?? selectedVariantName,
            'imagePath': _mainModel!.imagePath,
          };
          mergedMap.remove('variants');
          selectedVariant = ModelEntity.fromMap(mergedMap, langCode);
        } else {
          selectedVariant = null;
        }
      } else {
        selectedVariant = null;
      }
      _currentCapabilitiesSource = selectedVariant ?? _mainModel;
    } else if (isPluralModel) {
      selectedVariant =
          (selectedVariantName != null && selectedVariantName!.isNotEmpty)
              ? _modelService.getPreciseModelData(selectedVariantName!,
                  langCode: langCode)
              : null;
      _currentCapabilitiesSource = selectedVariant ?? _mainModel;
    } else {
      _currentCapabilitiesSource = _mainModel;
    }
  }

  void _updateComputedDisplayStrings(AppLocalizations localizations) {
    if (_mainModel == null) return;

    if (isPluralModel) {
      displaySummary = selectedVariant?.displaySummary ?? '';
      if (displaySummary.trim().isEmpty) {
        displaySummary = _mainModel!.displaySummary;
      }

      displayDescription = selectedVariant?.displayDescription ?? '';
      if (displayDescription.trim().isEmpty) {
        displayDescription = _mainModel!.displayDescription;
      }
    } else if (isCharacterModel) {
      displaySummary = _mainModel!.displaySummary;
      if (displaySummary.trim().isEmpty) {
        displaySummary = selectedBaseModel?.displaySummary ?? '';
      }

      displayDescription = _mainModel!.displayDescription;
      if (displayDescription.trim().isEmpty) {
        displayDescription = selectedBaseModel?.displayDescription ?? '';
      }
    } else {
      displaySummary = _mainModel!.displaySummary;
      displayDescription = _mainModel!.displayDescription;
    }

    final dataEntity = _currentCapabilitiesSource ?? _mainModel;

    final capacity = dataEntity?.context?.trim();
    displayContext = capacity == null || capacity == '0' ? '' : capacity;
    displayModality = dataEntity?.modalities['image'] == true
        ? localizations.multimodal
        : dataEntity?.modalities['text'] == true
            ? localizations.text
            : '';
  }

  List<String> _parseFeaturesData() {
    if (_mainModel == null) return [];
    final capabilities = _currentCapabilitiesSource ?? _mainModel!;
    final features = <String>[];
    if (_mainModel!.category == 'roleplay' || _mainModel!.category == 'self') {
      features.add('roleplay');
    }
    if (!_mainModel!.isServerSide) features.add('offline');
    if (isPluralModel) features.add('plural');

    // Modalities (Input/Recognition)
    if (capabilities.modalities['image'] == true) {
      features.add('image_recognition');
    }
    if (capabilities.modalities['video'] == true) {
      features.add('video_recognition');
    }
    if (capabilities.modalities['audio'] == true) {
      features.add('audio_recognition');
    }
    if (capabilities.modalities['file'] == true ||
        capabilities.modalities['document'] == true) {
      features.add('document');
    }

    // Outputs (Generation)
    if (capabilities.outputs['image'] == true) features.add('image_generation');
    if (capabilities.outputs['video'] == true) features.add('video_generation');
    if (capabilities.outputs['audio'] == true) features.add('audio_generation');

    if (capabilities.toolUse) features.add('tool_use');

    return features;
  }
}
