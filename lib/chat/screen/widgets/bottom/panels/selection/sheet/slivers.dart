part of '../sheet.dart';

extension _ModelSheetContentStateSlivers on _ModelSheetContentState {
  Widget _buildSliverHeader(String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: sp16, vertical: 12),
        child: Row(
          children: [
            Expanded(child: Container(height: 1, color: AppColors.border)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sp12),
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: categoryTitleSize,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryColor.inverted,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Expanded(child: Container(height: 1, color: AppColors.border)),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverGrid(List<ModelEntity> models) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: sp16),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: mainCardAspectRatio,
          crossAxisSpacing: sp12,
          mainAxisSpacing: sp12,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final model = models[index];
            return ModelCard(
              title: model.displayTitle,
              imagePath: model.imagePath ?? '',
              isSelected: widget.currentModelId == model.id,
              onBodyTap: () => _handleSelection(model.id),
              showExpansionArrow: false,
            );
          },
          childCount: models.length,
        ),
      ),
    );
  }

  /// Builds the offline model series list — identical to online series but
  /// shows only downloaded variants in the expansion panel.
  Widget _buildOfflineSeriesList(List<ModelEntity> seriesList) {
    // Separate: series models (with variants) vs single offline models
    final withVariants =
        seriesList.where((m) => m.variants?.isNotEmpty ?? false).toList();
    final withoutVariants = seriesList
        .where((m) => m.variants == null || m.variants!.isEmpty)
        .toList();

    return SliverMainAxisGroup(
      slivers: [
        // 1. Series with expandable variants (like online)
        if (withVariants.isNotEmpty) _buildOfflineSeriesRows(withVariants),
        // 2. Single offline models (no variants — old behavior grid)
        if (withoutVariants.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: sp16),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: mainCardAspectRatio,
                crossAxisSpacing: sp12,
                mainAxisSpacing: sp12,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final model = withoutVariants[index];
                  return ModelCard(
                    title: model.displayTitle,
                    imagePath: model.imagePath ?? '',
                    isSelected: widget.currentModelId == model.id,
                    onBodyTap: () => _handleSelection(model.id),
                    showExpansionArrow: false,
                  );
                },
                childCount: withoutVariants.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOfflineSeriesRows(List<ModelEntity> seriesList) {
    final int rowCount = (seriesList.length / 2).ceil();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: sp16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final int itemIndex = index * 2;
            final item1 = seriesList[itemIndex];
            final item2 = (itemIndex + 1 < seriesList.length)
                ? seriesList[itemIndex + 1]
                : null;

            final bool isItem1Expanded = _expandedSeriesId == item1.id;
            final bool isItem2Expanded =
                item2 != null && _expandedSeriesId == item2.id;

            final bool isItem1Active = _isSeriesActive(item1);
            final bool isItem2Active = item2 != null && _isSeriesActive(item2);

            // Determine if this series has multiple downloaded variants
            // (only show expansion arrow if more than 1 downloaded variant).
            final int item1DownloadedCount = _countDownloadedVariants(item1);
            final int item2DownloadedCount =
                item2 != null ? _countDownloadedVariants(item2) : 0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: sp12),
                  child: SizedBox(
                    height: (sw - (2 * sp16) - sp12) / 2 / mainCardAspectRatio,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ModelCard(
                            title: item1.series ?? item1.displayTitle,
                            imagePath: item1.imagePath ?? '',
                            isSelected: isItem1Active,
                            isExpanded: isItem1Expanded,
                            showExpansionArrow: item1DownloadedCount > 1,
                            onBodyTap: () => _handleSelection(item1.id),
                            onArrowTap: item1DownloadedCount > 1
                                ? () => _handleSeriesExpansion(item1.id)
                                : null,
                          ),
                        ),
                        SizedBox(width: sp12),
                        Expanded(
                          child: item2 != null
                              ? ModelCard(
                                  title: item2.series ?? item2.displayTitle,
                                  imagePath: item2.imagePath ?? '',
                                  isSelected: isItem2Active,
                                  isExpanded: isItem2Expanded,
                                  showExpansionArrow: item2DownloadedCount > 1,
                                  onBodyTap: () => _handleSelection(item2.id),
                                  onArrowTap: item2DownloadedCount > 1
                                      ? () => _handleSeriesExpansion(item2.id)
                                      : null,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
                _VariantsPanel(
                  seriesModel: item1,
                  isVisible: isItem1Expanded,
                  localizations: widget.localizations,
                  currentModelId: widget.currentModelId,
                  onSelect: _handleSelection,
                  width: sw,
                  padding: sp16,
                  iconSize: iconSize,
                  titleSize: categoryTitleSize,
                  downloadMap: widget.downloadMap,
                ),
                if (item2 != null)
                  _VariantsPanel(
                    seriesModel: item2,
                    isVisible: isItem2Expanded,
                    localizations: widget.localizations,
                    currentModelId: widget.currentModelId,
                    onSelect: _handleSelection,
                    width: sw,
                    padding: sp16,
                    iconSize: iconSize,
                    titleSize: categoryTitleSize,
                    downloadMap: widget.downloadMap,
                  ),
              ],
            );
          },
          childCount: rowCount,
        ),
      ),
    );
  }

  /// Counts how many variants of a model are downloaded.
  int _countDownloadedVariants(ModelEntity model) {
    if (model.variants == null || model.variants!.isEmpty) return 0;
    return model.variants!.keys
        .where((id) => widget.downloadMap[id] == true)
        .length;
  }

  Widget _buildSliverOnlineList(List<ModelEntity> seriesList) {
    final int rowCount = (seriesList.length / 2).ceil();

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: sp16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final int itemIndex = index * 2;
            final item1 = seriesList[itemIndex];
            final item2 = (itemIndex + 1 < seriesList.length)
                ? seriesList[itemIndex + 1]
                : null;

            final bool isItem1Expanded = _expandedSeriesId == item1.id;
            final bool isItem2Expanded =
                item2 != null && _expandedSeriesId == item2.id;

            final bool isItem1Active = _isSeriesActive(item1);
            final bool isItem2Active = item2 != null && _isSeriesActive(item2);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: sp12),
                  child: SizedBox(
                    height: (sw - (2 * sp16) - sp12) / 2 / mainCardAspectRatio,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ModelCard(
                            title: item1.displayTitle,
                            imagePath: item1.imagePath ?? '',
                            isSelected: isItem1Active,
                            isExpanded: isItem1Expanded,
                            showExpansionArrow: true,
                            onBodyTap: () => _handleSelection(item1.id),
                            onArrowTap: () => _handleSeriesExpansion(item1.id),
                          ),
                        ),
                        SizedBox(width: sp12),
                        Expanded(
                          child: item2 != null
                              ? ModelCard(
                                  title: item2.displayTitle,
                                  imagePath: item2.imagePath ?? '',
                                  isSelected: isItem2Active,
                                  isExpanded: isItem2Expanded,
                                  showExpansionArrow: true,
                                  onBodyTap: () => _handleSelection(item2.id),
                                  onArrowTap: () =>
                                      _handleSeriesExpansion(item2.id),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
                _VariantsPanel(
                  seriesModel: item1,
                  isVisible: isItem1Expanded,
                  localizations: widget.localizations,
                  currentModelId: widget.currentModelId,
                  onSelect: _handleSelection,
                  width: sw,
                  padding: sp16,
                  iconSize: iconSize,
                  titleSize: categoryTitleSize,
                ),
                if (item2 != null)
                  _VariantsPanel(
                    seriesModel: item2,
                    isVisible: isItem2Expanded,
                    localizations: widget.localizations,
                    currentModelId: widget.currentModelId,
                    onSelect: _handleSelection,
                    width: sw,
                    padding: sp16,
                    iconSize: iconSize,
                    titleSize: categoryTitleSize,
                  ),
              ],
            );
          },
          childCount: rowCount,
        ),
      ),
    );
  }
}
