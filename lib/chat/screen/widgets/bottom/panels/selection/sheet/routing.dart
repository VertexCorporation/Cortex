part of '../sheet.dart';

extension _ModelSheetContentStateRouting on _ModelSheetContentState {
  void _processData(List<ModelEntity> models) {
    final self = <ModelEntity>[];
    final offline = <ModelEntity>[];
    final character = <ModelEntity>[];
    final online = <ModelEntity>[];
    final video = <ModelEntity>[];
    final image = <ModelEntity>[];
    final audio = <ModelEntity>[];

    for (var m in models) {
      if (m.category == 'self') {
        self.add(m);
      } else if (m.category == 'roleplay') {
        character.add(m);
      } else if (m.type == 'offline') {
        // For offline models: check if it's a series with variants.
        if (m.variants != null && m.variants!.isNotEmpty) {
          // Series model: include it only if at least one variant is downloaded.
          final hasDownloadedVariant = m.variants!.keys.any(
            (variantId) => widget.downloadMap[variantId] == true,
          );
          if (hasDownloadedVariant) {
            offline.add(m);
          }
        } else {
          // Non-series offline model: use the old direct check.
          if (widget.downloadMap[m.id] == true) {
            offline.add(m);
          }
        }
      } else if (m.type == 'online') {
        if (m.category == 'video') {
          video.add(m);
        } else if (m.category == 'image') {
          image.add(m);
        } else if (m.category == 'audio') {
          audio.add(m);
        } else {
          online.add(m);
        }
      }
    }

    online.sort((a, b) => a.displayTitle.compareTo(b.displayTitle));
    video.sort((a, b) => a.displayTitle.compareTo(b.displayTitle));
    image.sort((a, b) => a.displayTitle.compareTo(b.displayTitle));
    audio.sort((a, b) => a.displayTitle.compareTo(b.displayTitle));
    offline.sort((a, b) =>
        (a.series ?? a.displayTitle).compareTo(b.series ?? b.displayTitle));

    _selfModels = self;
    _offlineModels = offline;
    _characterModels = character;
    _onlineSeries = online;
    _videoSeries = video;
    _imageSeries = image;
    _audioSeries = audio;
  }

  Future<void> _fetchAsync() async {
    if (!mounted) return;
    final modelService = context.read<ModelService>();
    final langCode = Localizations.localeOf(context).languageCode;
    final models = await modelService.getModels(langCode: langCode);

    if (mounted && models != null) {
      // Simulate a small delay if needed for smoother transition, or remove.
      // await Future.delayed(const Duration(milliseconds: 100));

      _updateView(() {
        _processData(models);
        _isLoading = false;
      });
    }
  }

  void _handleSeriesExpansion(String seriesId) {
    _updateView(() {
      if (_expandedSeriesId == seriesId) {
        _expandedSeriesId = null;
      } else {
        _expandedSeriesId = seriesId;
      }
    });
  }

  Future<String> _resolveSeriesSelection(String modelId) async {
    final allSeries = <ModelEntity>[
      ..._selfModels,
      ..._offlineModels,
      ..._onlineSeries,
      ..._videoSeries,
      ..._imageSeries,
      ..._audioSeries,
      ..._characterModels,
    ];

    final int seriesIndex = allSeries.indexWhere((m) => m.id == modelId);
    if (seriesIndex == -1) return modelId;

    final series = allSeries[seriesIndex];
    final variantsMap = series.variants;
    if (variantsMap == null || variantsMap.isEmpty) return modelId;

    // For offline series: only resolve to DOWNLOADED variants.
    if (series.type == 'offline') {
      final lastUsedId = await Variants.getLastSelectedVariant(series.id);
      // Check if last used variant is still downloaded.
      if (lastUsedId.isNotEmpty &&
          variantsMap.containsKey(lastUsedId) &&
          widget.downloadMap[lastUsedId] == true) {
        return lastUsedId;
      }
      // Fall back to first downloaded variant.
      for (final variantId in variantsMap.keys) {
        if (widget.downloadMap[variantId] == true) {
          return variantId;
        }
      }
      // No variant downloaded — should not happen (filtered in _processData).
      return modelId;
    }

    // Online series: original logic.
    final lastUsedId = await Variants.getLastSelectedVariant(series.id);
    if (lastUsedId.isNotEmpty && variantsMap.containsKey(lastUsedId)) {
      return lastUsedId;
    }
    // Prefer first non-premium variant to avoid unnecessary credit spend.
    for (final entry in variantsMap.entries) {
      final variantData = entry.value;
      if (variantData is Map<String, dynamic> &&
          variantData['tier'] != 'premium') {
        return entry.key;
      }
    }
    return variantsMap.keys.first;
  }

  Future<void> _handleSelection(String modelId) async {
    final model = _findModelById(modelId);
    if (model != null && model.isPremium && mounted) {
      final userProvider = context.read<UserProvider>();
      if (!userProvider.subscription.isActive) {
        showPremiumBottomSheet(context);
        return;
      }
    }
    final resolvedModelId = await _resolveSeriesSelection(modelId);
    widget.onModelSelected(resolvedModelId);
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  ModelEntity? _findModelById(String modelId) {
    final allSeries = <ModelEntity>[
      ..._selfModels,
      ..._offlineModels,
      ..._onlineSeries,
      ..._videoSeries,
      ..._imageSeries,
      ..._audioSeries,
      ..._characterModels,
    ];
    for (final model in allSeries) {
      if (model.id == modelId) return model;
      if (model.variants != null && model.variants!.containsKey(modelId)) {
        return model;
      }
    }
    return null;
  }

  bool _isSeriesActive(ModelEntity series) {
    if (widget.currentModelId == series.id) return true;
    if (series.variants != null) {
      return series.variants!.containsKey(widget.currentModelId);
    }
    return widget.currentModelId.startsWith('${series.id}-');
  }
}
