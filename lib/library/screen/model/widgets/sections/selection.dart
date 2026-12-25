part of '../sections.dart';

/// Displays the base model selection UI for custom models.
class BaseModelSelectionSection extends StatefulWidget {
  final ModelDetailProvider provider;

  const BaseModelSelectionSection({super.key, required this.provider});

  @override
  State<BaseModelSelectionSection> createState() =>
      _BaseModelSelectionSectionState();
}

class _BaseModelSelectionSectionState extends State<BaseModelSelectionSection> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final next = _searchController.text.toLowerCase().trim();
      if (_searchQuery != next) setState(() => _searchQuery = next);
    });
  }

  @override
  void didUpdateWidget(BaseModelSelectionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.provider.isBaseModelPanelExpanded &&
        oldWidget.provider.isBaseModelPanelExpanded) {
      _searchController.clear();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);

    if (widget.provider.availableBaseModels.isEmpty) {
      return const SizedBox.shrink();
    }

    final rawSelectedTitle = widget.provider.selectedBaseModel?.displayTitle;
    final selectedModelTitle =
        (rawSelectedTitle == null || rawSelectedTitle.trim().isEmpty)
            ? localizations.selectBaseModel
            : ModelDataUtils.cleanTitle(rawSelectedTitle);
    final isPremium = widget.provider.selectedBaseModel?.isPremium ?? false;

    return SectionContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: localizations.baseModelTitle),
          SizedBox(height: screenWidth * 0.01),
          Text(
            localizations.baseModelForCharacterDescription,
            style: TextStyle(
                color: AppColors.quinaryColor, fontSize: screenWidth * 0.035),
          ),
          SizedBox(height: screenWidth * 0.02),
          Material(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
            child: InkWell(
              onTap: () {
                CortexHaptics.lightImpact();
                widget.provider.toggleBaseModelPanelExpanded();
              },
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenWidth * 0.035,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OverflowText(
                        text: selectedModelTitle,
                        style: TextStyle(
                          color: AppColors.primaryColor.inverted,
                          fontSize: screenWidth * 0.042,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isPremium)
                      Padding(
                        padding: EdgeInsets.only(right: screenWidth * 0.02),
                        child: SvgPicture.asset(
                          height: CortexDesign.icon,
                          'assets/icons/sparkle.svg',
                          width: CortexDesign.icon,
                          colorFilter: ColorFilter.mode(
                            AppColors.primaryColor.inverted
                                .withValues(alpha: 0.8),
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    AnimatedRotation(
                      turns: widget.provider.isBaseModelPanelExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: VertexIcon(
                        Icons.keyboard_arrow_down,
                        color: AppColors.primaryColor.inverted,
                        size: CortexDesign.icon,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: widget.provider.isBaseModelPanelExpanded
                ? Padding(
                    padding: EdgeInsets.only(top: screenWidth * 0.02),
                    child: Column(
                      children: [
                        CortexSearchBar(
                          controller: _searchController,
                          hintText: AppLocalizations.of(context)!.searchHint,
                        ),
                        SizedBox(height: screenWidth * 0.02),
                        SearchResults(_searchQuery,
                            child: _buildBaseModelList(
                                context, context.read<ModelService>())),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// Builds the list of selectable base models with search filter.
  Widget _buildBaseModelList(BuildContext context, ModelService modelService) {
    final screenWidth = MediaQuery.sizeOf(context).width.clamp(320.0, 460.0);
    final screenHeight = MediaQuery.of(context).size.height;
    final langCode = Localizations.localeOf(context).languageCode;

    final List<Widget> variantListTiles = [];
    final double iconSize = screenWidth * 0.11;

    for (final series in widget.provider.availableBaseModels) {
      final variants = series.variants;
      if (variants == null || variants.isEmpty) continue;

      for (final entry in variants.entries) {
        final variantId = entry.key;
        if (entry.value is! Map<String, dynamic>) continue;

        final variantData = entry.value as Map<String, dynamic>;
        final variantEntity = ModelEntity.fromMap(variantData, langCode);
        final cleanedTitle =
            ModelDataUtils.cleanTitle(variantEntity.displayTitle);

        // Apply search filter
        if (_searchQuery.isNotEmpty &&
            !cleanedTitle.toLowerCase().contains(_searchQuery) &&
            !(series.series ?? series.displayTitle)
                .toLowerCase()
                .contains(_searchQuery)) {
          continue;
        }

        final imagePath = modelService.getModelImagePath(series);
        final bool isSvg = imagePath.endsWith('.svg');
        final bool isAsset = imagePath.startsWith('assets/');

        Widget imageWidget;
        if (isSvg) {
          imageWidget = Padding(
            padding: const EdgeInsets.all(2.0),
            child: SvgPicture.asset(
              height: CortexDesign.icon,
              width: CortexDesign.icon,
              imagePath,
              fit: BoxFit.contain,
              colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted, BlendMode.srcIn),
            ),
          );
        } else {
          final ImageProvider imgProvider =
              isAsset ? AssetImage(imagePath) : FileImage(File(imagePath));
          imageWidget = CircleAvatar(
            radius: iconSize / 2,
            backgroundImage: imgProvider,
            backgroundColor: Colors.transparent,
          );
        }

        variantListTiles.add(
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                CortexHaptics.lightImpact();
                final userProvider = context.read<UserProvider>();
                if (variantId != 'cortex/auto' &&
                    !userProvider.subscription.isActive) {
                  final target =
                      const UpgradeAccountScreen(showLoginFirst: false);
                  navigateToScreen(target, direction: const Offset(0.0, 1.0));
                  return;
                }
                widget.provider.selectBaseModel(context, variantId);
              },
              borderRadius: BorderRadius.circular(screenWidth * 0.02),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.03,
                  vertical: screenWidth * 0.025,
                ),
                child: Row(
                  children: [
                    Container(
                      width: iconSize,
                      height: iconSize,
                      decoration: const BoxDecoration(shape: BoxShape.circle),
                      child: imageWidget,
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    Expanded(
                      child: OverflowText(
                        text: cleanedTitle,
                        style: TextStyle(
                          color: AppColors.primaryColor.inverted,
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                      ),
                    ),
                    if (variantEntity.isPremium)
                      Padding(
                        padding: EdgeInsets.only(left: screenWidth * 0.02),
                        child: SvgPicture.asset(
                          height: CortexDesign.icon,
                          'assets/icons/sparkle.svg',
                          width: CortexDesign.icon,
                          colorFilter: ColorFilter.mode(
                              AppColors.primaryColor.inverted
                                  .withValues(alpha: 0.8),
                              BlendMode.srcIn),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }

    if (variantListTiles.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: screenWidth * 0.04),
        child: Center(
          child: Text(
            AppLocalizations.of(context)!.noMatchingModels,
            style: TextStyle(
                color: AppColors.quinaryColor, fontSize: screenWidth * 0.038),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
      ),
      constraints: BoxConstraints(maxHeight: screenHeight * 0.35),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
        child: ListView(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          children: variantListTiles,
        ),
      ),
    );
  }
}
