// Regression guard for the Poco F7 / narrow-screen RenderFlex overflow in
// the library category carousel: the per-card height slot must cover
// ModelTile's fixed-pixel floor (48 px control button), and OEM/enlarged
// text metrics must never push the column past the page box.

import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/utils.dart';
import 'package:cortex/library/screen/models/widgets/category.dart';
import 'package:cortex/library/screen/models/widgets/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Minimal connectivity stub, mirroring composer_recording_animation_test.dart.
class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A local (download-button) model with a framed SVG cover: the tallest tile
/// variant — the case that overflowed on the Poco F7.
ModelEntity _framedModel(String id) => ModelEntity(
      id: id,
      displayTitle: 'Çok uzun Türkçe model başlığı denemesi $id',
      producer: 'producer',
      type: 'offline',
      source: 'source',
      category: 'assistant',
      displaySummary: 'İki satıra sığmayabilen uzun Türkçe özet metni $id',
      displayDescription: 'description',
      imagePath: 'assets/icons/checkmark.svg',
      tier: 'free',
      size: 1024,
      ram: 2048,
      modalities: const {},
      outputs: const {},
      toolUse: false,
      isFullyLocalized: true,
    );

Widget _wrap(Widget child) => ChangeNotifierProvider<InternetProvider>(
      create: (_) => _Internet(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // MIUI-style enlarged system text.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('Large search creates only viewport tiles and ignores stale queries', (tester) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final models = List.generate(1000, (i) => _framedModel('item$i'));
    var built = 0;
    ModelsSearchController? search;
    await tester.pumpWidget(_wrap(Builder(builder: (context) {
      final controller = search ??= ModelsSearchController(
        context: context,
        focusNode: focus,
        allModels: models,
        downloadManagers: const {},
        downloadedFileStates: const {},
        getCompatibilityStatus: (_) {
          built++;
          return CompatibilityStatus.compatible;
        },
        openModelDetail: (_) {},
        removeModel: (_) async {},
        startChat: (id, server, {isCustomModel = false, modelPath}) async {},
        startDownload: ({required id, required url, required title}) {},
        cancelDownload: (_) {},
        resumeDownload: (_) {},
      );
      return ValueListenableBuilder<String>(
        valueListenable: controller.query,
        builder: (context, query, _) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: controller.buildSearchBar()),
            if (query.isNotEmpty) controller.buildResultsSliver(390),
          ],
        ),
      );
    })));
    await tester.pumpAndSettle();
    addTearDown(() => search?.dispose());
    final field = find.byType(TextField);
    await tester.enterText(field, 'not-present');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(field, 'ITEM');
    await tester.pump(const Duration(milliseconds: 60));
    expect(search!.query.value, isEmpty);
    await tester.pump(const Duration(milliseconds: 50));
    expect(search!.query.value, 'item');
    expect(built, inExclusiveRange(0, 50));
    expect(tester.takeException(), isNull);
    await tester.enterText(field, 'item5');
    await tester.enterText(field, '');
    await tester.pump(const Duration(milliseconds: 150));
    expect(search!.query.value, isEmpty);
    expect(find.byKey(const ValueKey('search-results-list')), findsNothing);
    final family = _framedModel('series').copyWith(
      type: 'online', series: 'Atlas', displayTitle: 'Atlas',
      variants: {'atlas-xl': {'title': 'Atlas Brilliant XL'}},
    );
    final local = _framedModel('local').copyWith(
      series: 'Atlas', displayTitle: 'Atlas Brilliant XL',
    );
    search!.downloadedFileStates = {'local': true};
    search!.updateModels([local, family]);
    expect(search!.matchingFamilies('brilliant'), [family]);
    expect(search!.matchingFamilies('atlas-xl'), [family]);
    expect(search!.matchingFamilies('Atlas'), [family]);
  });

  test('calculateCategoryHeight covers ModelTile fixed-pixel floor', () {
    const narrow = 393.8; // Poco F7 logical width
    final three = List.filled(3, <String, dynamic>{'id': 'x'});
    final height = ModelsBackendUtils.calculateCategoryHeight(three, narrow);
    // Real per-tile footprint: action column 0.045w + 48 px button + 0.016w
    // vertical padding, plus the inter-tile spacers.
    final floor = 3 * (narrow * 0.061 + 48) + 2 * narrow * 0.01;
    expect(height, greaterThan(floor));

    // The slot still grows with the screen on wide devices.
    final wide = ModelsBackendUtils.calculateCategoryHeight(three, 800);
    expect(wide, greaterThan(height));
  });

  for (final width in [393.8, 320.0]) {
    testWidgets('carousel column never overflows at $width px / 1.3 text scale',
        (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(ModelCategorySection(
        title: 'Category',
        models: [_framedModel('a'), _framedModel('b'), _framedModel('c')],
        downloadedStates: const {},
        downloadManagers: const {},
        getCompatibilityStatus: (_) => CompatibilityStatus.compatible,
        onModelTapped: (_) {},
        onRemovePressed: (_, _) async {},
        onChatPressed: (String id, bool isServerSide,
                {bool isCustomModel = false, String? modelPath}) async {},
        onDownloadPressed: ({required String id, required String? url, required String title}) async {},
        onCancelDownload: (_) {},
        onResumeDownload: (_) {},
      )));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // RenderFlex overflow (the Poco F7 crash class) throws during layout.
      expect(tester.takeException(), isNull);
    });
  }
}
