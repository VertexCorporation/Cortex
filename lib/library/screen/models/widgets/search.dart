import 'package:cortex/design.dart';
import 'package:cortex/search_bar.dart';

import 'dart:async';

import 'package:cortex/library/backend/utils.dart';
import 'package:cortex/library/utils.dart';
import 'package:flutter/material.dart';
import 'package:cortex/l10n/app_localizations.dart';

import '../../../../error.dart';
import 'cards.dart';
import '../../../backend/data/entity.dart';
import '../../../backend/download/download.dart';

class ModelsSearchController {
  ModelsSearchController({
    required this.context,
    required this.allModels,
    required this.downloadManagers,
    required this.downloadedFileStates,
    required this.getCompatibilityStatus,
    required this.openModelDetail,
    required this.removeModel,
    required this.startChat,
    required this.startDownload,
    required this.cancelDownload,
    required this.resumeDownload,
    required this.focusNode,
  }) {
    _controller.addListener(_onChanged);
  }

  final BuildContext context;
  final FocusNode focusNode;
  List<ModelEntity> allModels;
  Map<String, DownloadManager> downloadManagers;
  Map<String, bool> downloadedFileStates;
  final CompatibilityStatus Function(int? modelSizeInMB) getCompatibilityStatus;
  final void Function(String id) openModelDetail;
  final Future<void> Function(String id) removeModel;
  final Future<void> Function(
    String id,
    bool isServerSide, {
    bool isCustomModel,
    String? modelPath,
  })
  startChat;
  final void Function({
    required String id,
    required String url,
    required String title,
  })
  startDownload;
  final void Function(String id) cancelDownload;
  final void Function(String id) resumeDownload;

  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  final query = ValueNotifier<String>('');
  String _pending = '';
  final _index = Expando<String>();
  String _terms(ModelEntity model) => _index[model] ??= [
    model.displayTitle,
    model.series ?? '',
    model.id,
    ...?model.variants?.keys,
    for (final v in model.variants?.values.whereType<Map>() ?? const <Map>[])
      for (final k in ['id', 'title', 'displayTitle', 'name'])
        if (v[k] is String) v[k] as String,
  ].join(' ').toLowerCase();

  void updateModels(List<ModelEntity> newModels) {
    // The catalog selector already rebuilds the body when a download changes.
    allModels = newModels;
  }

  void _onChanged() {
    final next = _controller.text.trim().toLowerCase();
    if (next == _pending) return; // Ignore caret and composing range changes.
    _pending = next;
    _debounce?.cancel();
    if (next.isEmpty) {
      query.value = '';
    } else {
      _debounce = Timer(const Duration(milliseconds: 100), () {
        query.value = next;
      });
    }
  }

  Widget buildSearchBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    child: CortexSearchBar(
      controller: _controller,
      focusNode: focusNode,
      hintText: AppLocalizations.of(context)!.searchHint,
    ),
  );

  List<ModelEntity> matchingFamilies(String query) {
    final needle = query.trim().toLowerCase();
    final bySeries = <String, ModelEntity>{};
    for (final model in allModels) {
      if (!_terms(model).contains(needle)) continue;
      final series = model.series?.trim() ?? '';
      final key =
          series.isEmpty ||
              model.category == 'self' ||
              model.category == 'roleplay'
          ? 'id:${model.id}'
          : 'family:${series.toLowerCase()}';
      final current = bySeries[key];
      if (current == null ||
          (current.variants?.isEmpty ?? true) &&
              (model.variants?.isNotEmpty ?? false)) {
        bySeries[key] = model;
      }
    }
    return bySeries.values.toList(growable: false);
  }

  Widget buildResultsSliver(double width) {
    final results = matchingFamilies(query.value);
    if (results.isEmpty) {
      return SliverToBoxAdapter(
        child: _noResults(width, key: const ValueKey('no-results')),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 20),
      sliver: SliverList.builder(
        key: const ValueKey('search-results-list'),
        itemCount: results.length,
        itemBuilder: (context, index) {
          final model = results[index];
          return Center(
            key: ValueKey(model.id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: width < CortexDesign.medium ? width * .04 : 0,
                ),
                child: _buildResultTile(model),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _noResults(double w, {required Key key}) {
    final loc = AppLocalizations.of(context)!;
    final bool isTablet = w >= CortexDesign.medium;

    return Container(
      key: key,
      // Padding ensures it sits nicely under the search bar
      padding: EdgeInsets.only(
        top: isTablet ? 40 : w * .15,
        left: w * .05,
        right: w * .05,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Takes minimal vertical space
        children: [
          ErrorView(title: loc.noFoundTitle, message: loc.noFoundMessage),
        ],
      ),
    );
  }

  Widget _buildResultTile(ModelEntity model) {
    // The provider owns this read-only map. Online models need no manager.
    var activeId = model.id;
    var downloaded = downloadedFileStates[model.id] ?? false;
    if (!model.isServerSide && model.variants != null) {
      for (final id in model.variants!.keys) {
        if (downloadedFileStates[id] == true) downloaded = true;
        final variant = downloadManagers[id];
        if (variant != null && (variant.isDownloading || variant.isPaused)) {
          activeId = id;
        }
      }
    }
    final dm = model.isServerSide ? null : downloadManagers[activeId];
    final isEffectivelyDownloaded = downloaded || (dm?.isDownloaded ?? false);
    final compatibilityStatus = isEffectivelyDownloaded
        ? CompatibilityStatus.compatible
        : getCompatibilityStatus(model.size);

    return ModelTile(
      key: ValueKey(model.id),
      model: model,
      isLastInColumn: false,
      isSeeAll: true,
      manager: dm,
      compatibilityStatus: compatibilityStatus,
      isDownloaded: isEffectivelyDownloaded,
      onTileTap: () {
        openModelDetail(model.id);
      },
      onRemoveRequested: () => removeModel(model.id),
      onChatPressed: () => startChat(
        model.id,
        model.isServerSide,
        isCustomModel: model.isCustomModel,
        modelPath: null,
      ),
      onDownloadPressed: () {
        final isOfflineSeries =
            !model.isServerSide && (model.variants?.isNotEmpty ?? false);
        final url = isOfflineSeries
            ? ModelDataUtils.getOptimalDownloadUrl(model)
            : model.url;
        final id = isOfflineSeries
            ? (ModelDataUtils.getOptimalVariantId(model) ?? model.id)
            : model.id;
        startDownload(id: id, url: url ?? '', title: model.displayTitle);
      },
      onCancelDownload: () => cancelDownload(activeId),
      onResumeDownload: () => resumeDownload(activeId),
    );
  }

  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    query.dispose();
  }
}
