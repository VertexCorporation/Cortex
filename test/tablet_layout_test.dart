import 'package:cortex/design.dart';
import 'package:cortex/axon/helpers.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/backend/utils.dart';
import 'package:cortex/library/screen/models/widgets/cards.dart';
import 'package:cortex/maintenance.dart';
import 'package:cortex/library/screen/models/widgets/category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class Offline extends ChangeNotifier implements InternetProvider {
  @override
  Future<void> checkInternetConnection() async {}
  @override
  bool get isConnected => false;
  @override
  bool maintenanceOffline = true;
  @override
  void setMaintenanceOffline(bool value) {
    maintenanceOffline = value;
    notifyListeners();
  }
}

Widget app(Widget child) => MaterialApp(
  locale: const Locale('tr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void main() {
  testWidgets('subscribed Axon avatar paints a complete rotating ring', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const Center(
          child: AxonAvatar(
            size: 48,
            fontSize: 16,
            initials: 'C',
            isSubscribed: true,
          ),
        ),
      ),
    );
    final ring = find.descendant(
      of: find.byType(AxonAvatar),
      matching: find.byType(CustomPaint),
    );
    expect(ring, findsOneWidget);
    expect(tester.renderObject(ring), paints..circle(radius: 23));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.renderObject(ring), paints..circle(radius: 23));
  });
  testWidgets('Turkish library headings use consistent terms', (tester) async {
    await tester.pumpWidget(app(const Scaffold()));
    final l = AppLocalizations.of(tester.element(find.byType(Scaffold)))!;
    expect(l.onlineModels, 'Çevrim İçi Modeller');
    expect(l.localModels, 'Çevrim Dışı Modeller');
    expect(l.offlineModels, l.localModels);
  });

  testWidgets('landscape library keeps three rows visible and swipeable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final models = List.generate(
      4,
      (i) => ModelEntity.fromMap({
        'id': 'model$i',
        'type': 'offline',
        'title': 'Local model $i',
        'summary': 'A local language model for testing the layout.',
      }, 'tr'),
    );
    await tester.pumpWidget(
      app(
        ChangeNotifierProvider<InternetProvider>(
          create: (_) => Offline(),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 800,
                child: ModelCategorySection(
                  title: 'Yerel Modeller',
                  models: models,
                  downloadedStates: const {},
                  downloadManagers: const {},
                  getCompatibilityStatus: (_) => CompatibilityStatus.compatible,
                  onModelTapped: (_) {},
                  onRemovePressed: (_, _) async {},
                  onChatPressed: (
                    _,
                    _, {
                    bool isCustomModel = false,
                    String? modelPath,
                  }) async {},
                  onDownloadPressed: ({
                    required id,
                    required url,
                    required title,
                  }) async {},
                  onCancelDownload: (_) {},
                  onResumeDownload: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(PageView)).height, lessThan(300));
    final fog = tester.widget<ScrollFogHorizontal>(
      find.byType(ScrollFogHorizontal),
    );
    expect(fog.edgeOverflow, 0);
    expect(fog.endFogWidth, greaterThan(CortexDesign.libraryInset(1280)));
    expect(
      tester.getTopLeft(find.text('Yerel Modeller')).dx,
      tester.getTopLeft(find.byType(PageView)).dx +
          CortexDesign.libraryInset(1280),
    );
    expect(find.text('Bakımda').hitTestable(), findsNWidgets(3));
    await tester.drag(find.byType(PageView), const Offset(-640, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bakımda').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('tablet dimensions stop growing while phones keep their width', () {
    expect(CortexDesign.visualWidth(390), 390);
    expect(CortexDesign.visualWidth(1200), CortexDesign.visualWidth(800));
    expect(CortexDesign.modelSheetWidth(1200), 720);
    expect(CortexDesign.modelSheetWidth(390), 390);
  });
  for (final size in [
    const Size(1600, 1000),
    const Size(800, 1280),
    const Size(600, 420),
    const Size(390, 844),
  ]) {
    testWidgets('maintenance illustration never covers text at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(app(const MaintenanceScreen()));
      await tester.pumpAndSettle();
      final image = tester.getRect(find.byType(Image));
      if (size.width < 600) {
        expect(image.width, size.width);
        expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.cover);
      }
      for (final text in find.byType(Text).evaluate()) {
        expect(
          image.overlaps(tester.getRect(find.byWidget(text.widget))),
          isFalse,
        );
      }
      expect(find.byType(TextButton).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('only downloaded models can chat in maintenance', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final network = Offline();
    var chats = 0;
    Widget tile(String id, bool downloaded) => ModelTile(
      model: ModelEntity.fromMap({
        'id': id,
        'type': id == 'remote' ? 'online' : 'offline',
        'title': id,
        'tier': 'free',
      }, 'tr'),
      isLastInColumn: true,
      isSeeAll: false,
      isDownloaded: downloaded,
      compatibilityStatus: CompatibilityStatus.compatible,
      onTileTap: () {},
      onRemoveRequested: () async {},
      onChatPressed: () {
        chats++;
      },
      onDownloadPressed: () {},
      onCancelDownload: () {},
      onResumeDownload: () {},
    );
    await tester.pumpWidget(
      app(
        ChangeNotifierProvider<InternetProvider>.value(
          value: network,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 560,
                child: Column(
                  children: [
                    tile('local', true),
                    tile('missing', false),
                    tile('remote', false),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bakımda'), findsNWidgets(2));
    for (final button in tester.widgetList<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Bakımda'),
    )) {
      expect(button.onPressed, isNull);
    }
    await tester.tap(find.text('Sohbet'));
    expect(chats, 1);
    network.setMaintenanceOffline(false);
    await tester.pumpAndSettle();
    expect(find.text('Bakımda'), findsNothing);
    expect(find.text('İnternet bağlantısı yok.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
