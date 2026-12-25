import 'package:cortex/glass.dart';
import 'package:cortex/design.dart';
// lib/chat/screen/widgets/bottom/selection/sheet.dart

import 'package:cortex/chat/screen/widgets/bottom/panels/selection/skeleton.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/variants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../../../../../app.dart';
import '../../../../../../library/providers/local.dart';
import '../../../../../../server/user.dart';
import '../../../../../../fog.dart';
import 'cards/main.dart';
import 'cards/variant.dart';

import 'package:cortex/sheet.dart';
import 'package:cortex/library/screen/models/widgets/sheet.dart';

part 'sheet/slivers.dart';
part 'sheet/routing.dart';

Future<bool?> showModelSelectionSheet({
  required BuildContext context,
  required AppLocalizations localizations,
  required String currentModelId,
  required ValueChanged<String> onModelSelected,
  required List<ModelEntity> initialModels,
}) {
  FocusScope.of(context).unfocus();

  final modelService = context.read<ModelService>();
  final localStateProvider = context.read<ModelLocalStateProvider>();

  // Sync access for instant load check
  final cachedModels = initialModels.isNotEmpty
      ? initialModels
      : modelService.getCachedModelsSync();
  final downloadMap = localStateProvider.downloadCompleted;

  return showCortexSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    useSafeArea: false,
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width,
    ),
    builder: (BuildContext modalContext) {
      return ScaledBottomSheet(
        child: _ModelSheetContent(
          localizations: localizations,
          currentModelId: currentModelId,
          onModelSelected: onModelSelected,
          initialModels: cachedModels,
          downloadMap: downloadMap,
        ),
      );
    },
  );
}

class _ModelSheetContent extends StatefulWidget {
  final AppLocalizations localizations;
  final String currentModelId;
  final ValueChanged<String> onModelSelected;
  final List<ModelEntity>? initialModels;
  final Map<String, bool> downloadMap;

  const _ModelSheetContent({
    required this.localizations,
    required this.currentModelId,
    required this.onModelSelected,
    required this.initialModels,
    required this.downloadMap,
  });

  @override
  State<_ModelSheetContent> createState() => _ModelSheetContentState();
}

class _ModelSheetContentState extends State<_ModelSheetContent>
    with TickerProviderStateMixin {
  // Data Lists
  List<ModelEntity> _selfModels = [];
  List<ModelEntity> _offlineModels = [];
  List<ModelEntity> _onlineSeries = [];
  List<ModelEntity> _videoSeries = [];
  List<ModelEntity> _imageSeries = [];
  List<ModelEntity> _audioSeries = [];
  List<ModelEntity> _characterModels = [];

  bool _isLoading = true;
  String? _expandedSeriesId;

  // Cached Layout Values
  late double sw;
  late double sh;
  late double sp16;
  late double sp12;
  late double sp8;
  late double iconSize;
  late double titleSize;
  late double categoryTitleSize;
  late double mainCardAspectRatio;

  @override
  void initState() {
    super.initState();

    if (widget.initialModels != null && widget.initialModels!.isNotEmpty) {
      _processData(widget.initialModels!);
      _isLoading = false;
    }
    // _fetchAsync() is now called in didChangeDependencies
    // to safely access Localizations and context
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Check missing initial models safely here where context/localization is ready
    if (_isLoading &&
        (widget.initialModels == null || widget.initialModels!.isEmpty)) {
      // Delay fetch to avoid calling Provider's API that triggers notifyListeners
      // while the widget tree is currently building (setState() / markNeedsBuild() exception).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchAsync();
      });
    }

    sw = MediaQuery.sizeOf(context).width;
    sh = MediaQuery.sizeOf(context).height;

    sp16 = sw * 0.04;
    sp12 = sw * 0.03;
    sp8 = sw * 0.02;
    final bool isTablet = sw >= CortexDesign.medium;
    titleSize = isTablet ? sw * 0.035 : sw * 0.055;
    categoryTitleSize = isTablet ? sw * 0.025 : sw * 0.038;
    iconSize = isTablet ? sw * 0.03 : sw * 0.05;

    final gridWidth = sw - (2 * sp16);
    final itemWidth = (gridWidth - sp12) / 2;
    final desiredHeight = sh * 0.085;
    mainCardAspectRatio = itemWidth / desiredHeight;
  }

  // Internal controller for the list content
  final ScrollController _internalScrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    final double topRadius = sw * 0.07;

    final bool cortexVisible = true;

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 1.0,
      snap: true,
      snapSizes: const [0.55, 1.0],
      expand: false,
      builder: (context, sheetScrollController) {
        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // 1. HEADER AREA (Always visible, handled by Sheet Controller)
              SingleChildScrollView(
                controller: sheetScrollController,
                physics: const ClampingScrollPhysics(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {}, // Capture taps
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: sw * 0.08),
                      // Handle Bar
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        width: sw * 0.12,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.quaternaryColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      // Title
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Center(
                          child: Text(
                            widget.localizations.allModels,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: titleSize,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryColor.inverted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 2. CONTENT AREA (Switches between Skeleton and Real Data)
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOutQuart,
                  switchOutCurve: Curves.easeInQuart,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: _isLoading
                      ? const ModelSelectionSkeleton(key: ValueKey('skeleton'))
                      : ScrollFog(
                          key: const ValueKey('content'),
                          scrollController: _internalScrollController,
                          topFogHeight: 20,
                          bottomFogHeight: 50,
                          child: CustomScrollView(
                            controller: _internalScrollController,
                            physics: const ClampingScrollPhysics(),
                            slivers: [
                              // --- DYNAMIC CHAT (CORTEX) ---
                              if (cortexVisible) ...[
                                _buildSliverHeader(
                                    widget.localizations.dynamicChatTitle),
                                SliverPadding(
                                  padding:
                                      EdgeInsets.symmetric(horizontal: sp16),
                                  sliver: SliverToBoxAdapter(
                                    child: Center(
                                      child: SizedBox(
                                        width: (sw - (2 * sp16) - sp12) / 2,
                                        height: sh * 0.085,
                                        child: ModelCard(
                                          title: 'Cortex',
                                          imagePath: 'assets/cortex.svg',
                                          isSelected: widget.currentModelId ==
                                              'cortex/auto',
                                          onBodyTap: () =>
                                              _handleSelection('cortex/auto'),
                                          showExpansionArrow: false,
                                          backgroundGradient: LinearGradient(
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                            stops: const [0.1, 1],
                                            colors: [
                                              Colors.blueAccent
                                                  .withValues(alpha: 0.0),
                                              Colors.blueAccent
                                                  .withValues(alpha: 0.2),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],

                              if (_selfModels.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.customModels),
                                _buildSliverGrid(_selfModels),
                              ],
                              if (_offlineModels.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.offlineModels),
                                _buildOfflineSeriesList(_offlineModels),
                              ],
                              if (_onlineSeries.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.languageModels),
                                _buildSliverOnlineList(_onlineSeries),
                              ],
                              if (_videoSeries.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.videoModels),
                                _buildSliverOnlineList(_videoSeries),
                              ],
                              if (_imageSeries.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.imageModels),
                                _buildSliverOnlineList(_imageSeries),
                              ],
                              if (_audioSeries.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.audioModels),
                                _buildSliverOnlineList(_audioSeries),
                              ],
                              if (_characterModels.isNotEmpty) ...[
                                _buildSliverHeader(
                                    widget.localizations.characterModels),
                                _buildSliverGrid(_characterModels),
                              ],

                              SliverPadding(
                                padding: EdgeInsets.only(
                                  bottom:
                                      MediaQuery.paddingOf(context).bottom + 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }


  void _updateView(void Function() change) => setState(change);
}

class _VariantsPanel extends StatelessWidget {
  final ModelEntity seriesModel;
  final bool isVisible;
  final AppLocalizations localizations;
  final String currentModelId;
  final ValueChanged<String> onSelect;
  final double width;
  final double padding;
  final double iconSize;
  final double titleSize;

  /// If provided, only variants with downloadMap[id] == true are shown.
  final Map<String, bool>? downloadMap;

  const _VariantsPanel({
    required this.seriesModel,
    required this.isVisible,
    required this.localizations,
    required this.currentModelId,
    required this.onSelect,
    required this.width,
    required this.padding,
    required this.iconSize,
    required this.titleSize,
    this.downloadMap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedCrossFade(
      firstChild: SizedBox(width: width, height: 0),
      secondChild: _buildContent(),
      crossFadeState:
          isVisible ? CrossFadeState.showSecond : CrossFadeState.showFirst,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 250),
      sizeCurve: Curves.fastOutSlowIn,
      firstCurve: Curves.easeOut,
      secondCurve: Curves.easeIn,
      alignment: Alignment.topCenter,
    );
  }

  Widget _buildContent() {
    final variantsMap = seriesModel.variants ?? {};
    if (variantsMap.isEmpty) return const SizedBox.shrink();

    // Build variant list, optionally filtering by download status.
    final List<Map<String, dynamic>> variants = variantsMap.entries.where((e) {
      // If downloadMap is provided, only show downloaded variants.
      if (downloadMap != null) {
        return downloadMap![e.key] == true;
      }
      return true;
    }).map((e) {
      if (e.value is Map<String, dynamic>) {
        return e.value as Map<String, dynamic>;
      }
      return {'id': e.key, 'title': e.key};
    }).toList();

    if (variants.isEmpty) return const SizedBox.shrink();

    final gridWidth = width - (2 * padding) - (2 * padding);
    final sp8 = width * 0.02;
    final itemWidth = (gridWidth - sp8) / 2;
    final itemHeight = 45.0;
    final variantRatio = itemWidth / itemHeight;

    return Container(
      width: width,
      margin: EdgeInsets.only(bottom: padding),
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: CortexGlass.fill,
        borderRadius: BorderRadius.circular(width * 0.05),
        border: Border.all(color: CortexGlass.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/icons/route.svg',
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter:
                    ColorFilter.mode(AppColors.tertiaryColor, BlendMode.srcIn),
              ),
              SizedBox(width: sp8),
              Text(
                "${seriesModel.series ?? seriesModel.displayTitle} ${localizations.variants}",
                style: TextStyle(
                    fontSize: titleSize * 0.8,
                    color: AppColors.tertiaryColor,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: sp8),
            child: Text(
              localizations.variantsDescription,
              style: TextStyle(
                fontSize: titleSize * 0.75,
                fontStyle: FontStyle.normal,
                color: AppColors.tertiaryColor.withValues(alpha: 0.8),
                height: 1.3,
              ),
            ),
          ),
          SizedBox(height: sp8),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: variantRatio,
              crossAxisSpacing: sp8,
              mainAxisSpacing: sp8,
            ),
            itemCount: variants.length,
            itemBuilder: (context, index) {
              final variant = variants[index];
              final String id = variant['id'];
              final String title = variant['title'] ?? id;
              final bool isPremium = variant['tier'] == 'premium';
              // Show the variant as selected if it matches the current model.
              final bool isSelected = currentModelId == id;

              return ModelVariantCard(
                title: title,
                isSelected: isSelected,
                isPremium: isPremium,
                onTap: () => onSelect(id),
              );
            },
          ),
        ],
      ),
    );
  }
}
