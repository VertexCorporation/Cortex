import 'package:cortex/fog.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/features/button.dart';

import 'dart:async';

import 'package:cortex/brand/icon.dart';
import 'package:cortex/l10n/app_localizations_en.dart';
import 'package:cortex/l10n/app_localizations_tr.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/plugins/categories.dart';
import 'package:cortex/plugins/model.dart';
import 'package:cortex/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

import 'plugins_test.dart' show FakeApi, host;

void main() {
  testWidgets('selected offline action uses a glow without a checkmark', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const Scaffold(
          body: FeaturesSheetButton(
            title: 'Use offline',
            iconPath: 'assets/icons/context.svg',
            onTap: null,
            isSelected: true,
          ),
        ),
      ),
    );
    final surface = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    expect((surface.decoration! as BoxDecoration).boxShadow, isNotEmpty);
    expect(find.byIcon(Icons.check), findsNothing);
  });
  testWidgets('horizontal fog follows the physical trailing edge in RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 150,
              height: 50,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: const SizedBox(width: 400, height: 50),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    Offset edges() => tester.allRenderObjects
        .whereType<RenderScrollFog>()
        .toSet()
        .single
        .edgeWidths;
    expect(edges().dx, greaterThan(0));
    expect(edges().dy, 0);
  });

  test('category labels use locale and preserve acronyms', () {
    final en = AppLocalizationsEn();
    expect(pluginCategoryLabel(en, 'ai_agents'), 'AI Agents');
    expect(pluginCategoryLabel(en, 'email'), 'E-mail');
    expect(pluginCategoryLabel(en, 'crm api'), 'CRM API');
    expect(
      pluginCategoryLabel(AppLocalizationsTr(), 'ai agents'),
      'Yapay Zekâ Ajanları',
    );
  });
  test('catalog publishes text without waiting for icons', () async {
    final ready = Completer<void>();
    final model = PluginCatalog(
      FakeApi(),
      'tr',
      prepare: (items) {
        expect(items.first.name, 'Gmail');
        return ready.future;
      },
    );
    addTearDown(model.dispose);
    final load = model.load();
    await Future<void>.delayed(Duration.zero);
    expect(model.loading, isFalse);
    expect(model.items.keys, contains('gmail'));
    ready.complete();
    await load;
    expect(model.loading, isFalse);
    expect(model.items.keys, contains('gmail'));
  });
  testWidgets('prefix constraints do not enlarge artwork', (tester) async {
    await tester.pumpWidget(
      host(
        const Scaffold(
          body: Row(
            children: [
              SizedBox.square(
                dimension: 48,
                child: VertexIcon(Icons.search, size: 20),
              ),
              SizedBox.square(
                dimension: 48,
                child: VertexIcon(Icons.mail_outline, size: 20),
              ),
              SizedBox.square(
                dimension: 48,
                child: VertexIcon(Icons.lock_outline, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
    for (final svg in tester.widgetList<SvgPicture>(find.byType(SvgPicture))) {
      expect(svg.width, 18);
      expect(svg.height, 18);
    }
    expect(find.byType(SvgPicture), findsNWidgets(3));
    for (final e in find.byType(SvgPicture).evaluate()) {
      expect(e.size, const Size(18, 18));
    }
  });
  testWidgets('only overflowing edges get fog and update after scrolling', (
    tester,
  ) async {
    final c = ScrollController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        Scaffold(
          body: SizedBox(
            height: 100,
            child: ListView(
              controller: c,
              children: const [SizedBox(height: 400)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    Offset edges() => tester.allRenderObjects
        .whereType<RenderScrollFog>()
        .toSet()
        .single
        .edgeWidths;
    expect(edges().dx, 0);
    expect(edges().dy, greaterThan(0));
    c.jumpTo(50);
    await tester.pumpAndSettle();
    expect(edges().dx, greaterThan(0));
    expect(edges().dy, greaterThan(0));
    c.jumpTo(c.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(edges().dx, greaterThan(0));
    expect(edges().dy, 0);
  });
  testWidgets('sheet progress only animates the grip while busy', (
    tester,
  ) async {
    final busy = ValueNotifier(false);
    addTearDown(busy.dispose);
    await tester.pumpWidget(
      host(
        Scaffold(
          body: ScaledBottomSheet(
            child: Column(
              children: [
                const PanelGrip(),
                ValueListenableBuilder<bool>(
                  valueListenable: busy,
                  builder: (_, active, _) => SheetBusy(active),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Shimmer), findsNothing);
    busy.value = true;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.getSize(find.byType(Shimmer)).width, 76);
    busy.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(Shimmer), findsNothing);
  });
  testWidgets('all skeleton layouts fit compact screens', (tester) async {
    for (final layout in LoadingLayout.values) {
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SizedBox(
              width: 320,
              height: 190,
              child: CortexSkeleton(layout),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(Shimmer), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
