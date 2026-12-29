import 'package:cortex/axon/content.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/settings/data_sync/screen.dart';
import 'package:cortex/settings/providers/general.dart';
import 'package:cortex/settings/sections/data_sync.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:cortex/sync/controller.dart';
import 'package:cortex/sync/storage_usage.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

class _General extends ChangeNotifier implements SettingsGeneralProvider {
  @override
  bool get isAnonymous => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sync extends ChangeNotifier implements SyncController {
  @override
  bool get isSignedIn => true;
  @override
  bool get isBusy => false;
  @override
  bool get canCancel => false;
  @override
  bool get enabled => false;
  @override
  bool get wifiOnly => true;
  @override
  bool get syncChats => true;
  @override
  bool get syncMedia => false;
  @override
  bool get isLoadingUsage => false;
  @override
  SyncPhase get phase => SyncPhase.disabled;
  @override
  StorageUsage get localUsage => StorageUsage.empty;
  @override
  Null get cloudUsage => null;
  @override
  DateTime? get lastSuccessAt => null;
  @override
  Future<void> refreshUsage({bool includeCloud = true}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final theme in ['light', 'dark']) {
    testWidgets('All four settings sheets open and close at 320px in $theme', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      AppColors.currentTheme = theme;
      addTearDown(() => AppColors.currentTheme = 'light');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsGeneralProvider>(
              create: (_) => _General(),
            ),
            ChangeNotifierProvider<SyncController>(create: (_) => _Sync()),
          ],
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: theme == 'dark' ? ThemeData.dark() : ThemeData.light(),
            home: const Scaffold(body: DataSyncSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingRow), findsNWidgets(4));
      for (final panel in SyncPanel.values) {
        await tester.tap(find.byType(SettingRow).at(panel.index));
        await tester.pumpAndSettle();
        expect(
          tester.widget<DataSyncPanel>(find.byType(DataSyncPanel)).panel,
          panel,
        );
        expect(tester.takeException(), isNull);
        Navigator.pop(tester.element(find.byType(DataSyncPanel)));
        await tester.pumpAndSettle();
        expect(find.byType(DataSyncPanel), findsNothing);
      }
    });
  }
  testWidgets(
    'Search lifts shortcuts and blurs the fading footer, then reverses',
    (tester) async {
      final anim = AnimationController(vsync: tester);
      addTearDown(anim.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AxonSearchTransition(
                  animation: anim,
                  child: const Text('header'),
                ),
                AxonSearchTransition(
                  animation: anim,
                  footer: true,
                  child: const Text('footer'),
                ),
              ],
            ),
          ),
        ),
      );
      final y = tester.getTopLeft(find.text('header')).dy;
      anim.value = .5;
      await tester.pump();
      expect(tester.getTopLeft(find.text('header')).dy, lessThan(y));
      expect(
        tester.widget<ImageFiltered>(find.byType(ImageFiltered)).enabled,
        isTrue,
      );
      for (final label in ['header', 'footer']) {
        expect(
          tester
              .widget<Opacity>(
                find
                    .ancestor(
                      of: find.text(label),
                      matching: find.byType(Opacity),
                    )
                    .first,
              )
              .opacity,
          closeTo(.5, .1),
        );
      }
      anim.value = 0;
      await tester.pump();
      expect(tester.getTopLeft(find.text('header')).dy, y);
      expect(
        tester.widget<ImageFiltered>(find.byType(ImageFiltered)).enabled,
        isFalse,
      );
    },
  );
  testWidgets('Catalog has one shimmer without duplicate filter controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CortexSkeleton(LoadingLayout.plugins, showHeader: false),
        ),
      ),
    );
    expect(find.byType(Shimmer), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
