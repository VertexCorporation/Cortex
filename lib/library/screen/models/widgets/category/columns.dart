part of '../category.dart';

extension _ModelCategorySectionStateColumns on _ModelCategorySectionState {
  Widget _buildModelColumn(
    List<ModelEntity> models,
    double screenWidth,
    int index,
  ) {
    final start = index * _ModelCategorySectionState._perColumn;
    final end = (start + _ModelCategorySectionState._perColumn).clamp(0, models.length);
    final columnModels = models.sublist(start, end);
    return Padding(
      padding: EdgeInsetsDirectional.only(end: screenWidth * 0.001),
      child: ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          // Safety net: the page box height comes from
          // ModelsBackendUtils.calculateCategoryHeight, an estimate.
          // If tile content ever outgrows it (exotic OEM fonts, future
          // tile edits), clip the bleed instead of throwing a RenderFlex
          // overflow; when content fits this is a no-op.
          minHeight: 0,
          maxHeight: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: columnModels.map((model) {
              bool isDownloaded = widget.downloadedStates[model.id] ?? false;
              DownloadManager? manager =
                  model.isServerSide ? null : widget.downloadManagers[model.id];

              // Offline Series Dashboard Logic: check variants for active metrics
              if (!model.isServerSide &&
                  (model.variants?.isNotEmpty ?? false)) {
                bool anyVariantDownloaded = false;
                bool anyVariantDownloading = false;
                DownloadManager? activeVariantManager;

                for (final variantKey in model.variants!.keys) {
                  if (widget.downloadedStates[variantKey] == true) {
                    anyVariantDownloaded = true;
                  }
                  final m = widget.downloadManagers[variantKey];
                  if (m != null && (m.isDownloading || m.isPaused)) {
                    anyVariantDownloading = true;
                    activeVariantManager = m;
                  }
                }

                isDownloaded = anyVariantDownloaded;
                if (anyVariantDownloading && activeVariantManager != null) {
                  manager = activeVariantManager;
                }
              }

              final compatibilityStatus = isDownloaded
                  ? CompatibilityStatus.compatible
                  : widget.getCompatibilityStatus(model.size);

              return ModelTile(
                model: model,
                isLastInColumn: model == columnModels.last,
                isSeeAll: false,
                manager: manager,
                isDownloaded: isDownloaded,
                compatibilityStatus: compatibilityStatus,
                onTileTap: () => widget.onModelTapped(model),
                onRemoveRequested: () async {
                  CortexHaptics.mediumImpact();
                  await widget.onRemovePressed(model.id, model.displayTitle);
                },
                onChatPressed: () => widget.onChatPressed(
                  model.id,
                  model.isServerSide,
                  isCustomModel: model.isCustomModel,
                  modelPath: null,
                ),
                onDownloadPressed: () {
                  final isOfflineSeries = !model.isServerSide &&
                      (model.variants?.isNotEmpty ?? false);
                  widget.onDownloadPressed(
                    id: isOfflineSeries
                        ? (ModelDataUtils.getOptimalVariantId(model) ??
                            model.id)
                        : model.id,
                    url: isOfflineSeries
                        ? ModelDataUtils.getOptimalDownloadUrl(model)
                        : model.url,
                    title: model.displayTitle,
                  );
                },
                onCancelDownload: () {
                  if (!model.isServerSide &&
                      (model.variants?.isNotEmpty ?? false)) {
                    for (final variantKey in model.variants!.keys) {
                      final m = widget.downloadManagers[variantKey];
                      if (m != null && (m.isDownloading || m.isPaused)) {
                        widget.onCancelDownload(variantKey);
                      }
                    }
                  } else {
                    widget.onCancelDownload(model.id);
                  }
                },
                onResumeDownload: () {
                  if (!model.isServerSide &&
                      (model.variants?.isNotEmpty ?? false)) {
                    for (final variantKey in model.variants!.keys) {
                      final m = widget.downloadManagers[variantKey];
                      if (m != null && m.isPaused) {
                        widget.onResumeDownload(variantKey);
                      }
                    }
                  } else {
                    widget.onResumeDownload(model.id);
                  }
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  String _getLocalizedCategory(String cat, AppLocalizations loc) {
    if (cat == 'categoryAll') return loc.categoryAll;
    if (cat == 'categoryFree') return loc.categoryFree;
    if (cat == 'categoryPremium') return loc.categoryPremium;
    if (cat == 'categoryVideo') return loc.categoryVideo;
    if (cat == 'categoryPhoto') return loc.categoryPhoto;
    if (cat == 'categoryMasculine') return loc.categoryMasculine;
    if (cat == 'categoryFeminine') return loc.categoryFeminine;
    if (cat == 'categoryInanimate') return loc.categoryInanimate;
    return cat;
  }
}
