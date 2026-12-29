import 'dart:ui' as ui;

import 'package:cortex/axon/transition.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Closing Axon cannot claim the next system back', (tester) async {
    final drawer = AnimationController(
      vsync: tester,
      duration: axonOpenDuration,
      value: 1,
    );
    addTearDown(drawer.dispose);
    expect(axonOwnsBack(drawer), isTrue);
    drawer.animateTo(0);
    await tester.pumpAndSettle();
    expect(drawer.isCompleted, isTrue);
    expect(drawer.value, 0);
    expect(axonOwnsBack(drawer), isFalse);
    drawer.value = .4;
    expect(axonOwnsBack(drawer), isFalse);
    drawer.animateTo(1);
    await tester.pumpAndSettle();
    expect(axonOwnsBack(drawer), isTrue);
  });

  testWidgets('Axon notices rise from the bottom above the footer', (tester) async {
    final footerKey = IntrovertNotificationService.footer;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(key: footerKey, width: 320, height: 56),
        ),
      ),
    );

    final placement = IntrovertNotificationService.axonPlacement();
    expect(placement.fromTop, isFalse);
    expect(placement.drawer, isTrue);
    expect(placement.bounds, tester.getRect(find.byKey(footerKey)));

    await tester.pumpWidget(const SizedBox.shrink());
    final fallback = IntrovertNotificationService.axonPlacement();
    expect(fallback.fromTop, isFalse);
    expect(fallback.bounds, isNull);
  });

  test('Axon opening takes 200 ms and respects partial drags and motion settings', () {
    expect(axonSettleDuration(from: 0, target: 1, reduced: false),
        const Duration(milliseconds: 200));
    expect(axonSettleDuration(from: .75, target: 1, reduced: false),
        const Duration(milliseconds: 50));
    expect(axonSettleDuration(from: 0, target: 1, reduced: true), Duration.zero);
  });

  const body = ValueKey('body');
  const footer = ValueKey('footer');

  Widget frame(double progress, {bool reduced = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: AxonTransition(
        progress: progress,
        surface: Colors.black,
        child: const Stack(
          fit: StackFit.expand,
          children: [
            AxonBody(child: SizedBox(key: body)),
            AxonFooterAction(child: SizedBox(key: footer)),
          ],
        ),
      ),
    ),
  );

  testWidgets('body tracks a reversing drag while the footer stays anchored', (
    tester,
  ) async {
    await tester.pumpWidget(frame(0));
    expect(find.byKey(body), findsNothing);
    await tester.pumpWidget(frame(.5));
    final mid = tester.getTopLeft(find.byKey(body)).dx;
    expect(mid, closeTo(-tester.getSize(find.byKey(body)).width * .15, .01));
    await tester.pumpWidget(frame(.8));
    expect(tester.getTopLeft(find.byKey(body)).dx, greaterThan(mid));
    await tester.pumpWidget(frame(.5));
    expect(tester.getTopLeft(find.byKey(body)).dx, mid);
    await tester.pumpWidget(frame(1));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(body)), Offset.zero);
    expect(tester.getTopLeft(find.byKey(footer)), Offset.zero);
    await tester.pumpWidget(frame(0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(find.byKey(footer)), Offset.zero);
    expect(find.byKey(footer).hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(footer), findsNothing);
  });

  testWidgets('both footer actions only fade and defocus, even on reversal', (
    tester,
  ) async {
    Widget actions(double p) => MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: AxonTransition(
          progress: p,
          surface: Colors.black,
          child: const Stack(
            children: [
              Positioned(
                left: 18,
                bottom: 14,
                child: AxonFooterAction(child: SizedBox.square(dimension: 48)),
              ),
              Positioned(
                right: 18,
                bottom: 14,
                child: AxonFooterAction(
                  child: SizedBox(width: 112, height: 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final buttons = find.descendant(
      of: find.byType(AxonFooterAction),
      matching: find.byType(SizedBox),
    );
    await tester.pumpWidget(actions(1));
    final positions = [
      for (int i = 0; i < 2; i++) tester.getRect(buttons.at(i)),
    ];
    for (final p in [0.0, 1.0, .45, .8, 1.0]) {
      await tester.pumpWidget(actions(p));
      for (int tick = 0; tick < 4; tick++) {
        await tester.pump(const Duration(milliseconds: 24));
        for (int i = 0; i < 2; i++) {
          expect(tester.getRect(buttons.at(i)), positions[i]);
          final action = find.byType(AxonFooterAction).at(i);
          final alpha = tester
              .widget<Opacity>(
                find.descendant(of: action, matching: find.byType(Opacity)),
              )
              .opacity;
          expect(alpha, inExclusiveRange(0, 1));
          final filter = tester.widget<ImageFiltered>(
            find.descendant(of: action, matching: find.byType(ImageFiltered)),
          );
          expect(filter.enabled, isTrue);
          final sigma = 5.0 * (1 - alpha);
          expect(
            filter.imageFilter,
            ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          );
        }
      }
    }
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<ImageFiltered>(find.byType(ImageFiltered))
          .every((f) => !f.enabled),
      isTrue,
    );
    expect(
      tester
          .widgetList<Opacity>(find.byType(Opacity))
          .every((o) => o.opacity == 1),
      isTrue,
    );
  });

  testWidgets('reduced motion skips travel and the closing tail', (
    tester,
  ) async {
    await tester.pumpWidget(frame(.5, reduced: true));
    expect(tester.getTopLeft(find.byKey(body)), Offset.zero);
    expect(tester.getTopLeft(find.byKey(footer)), Offset.zero);
    await tester.pumpWidget(frame(0, reduced: true));
    await tester.pumpAndSettle();
    expect(find.byKey(footer), findsNothing);
  });

  testWidgets('the moving edge fades to the backdrop and clears when open', (
    tester,
  ) async {
    final key = GlobalKey();
    Future<List<int>> sample(double p) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(),
              child: ColoredBox(
                color: Colors.black,
                child: AxonTransition(
                  progress: p,
                  surface: Colors.black,
                  child: const AxonBody(child: ColoredBox(color: Colors.white)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(() => boundary.toImage());
      final bytes = await tester.runAsync(() => image!.toByteData());
      final w = image!.width;
      final row = image.height ~/ 2;
      image.dispose();
      return [
        for (final x in [.10, .45, .65, .848, .86, .99])
          bytes!.getUint8(4 * (row * w + (x * w).floor())),
      ];
    }

    final mid = await sample(.5);
    // The fade now spans most of the moving layer at half travel.
    expect(mid[0], inInclusiveRange(85, 110));
    expect(mid[1], lessThan(mid[0] * .8));
    expect(mid[2], lessThan(mid[0] * .3));
    expect(mid[1], inExclusiveRange(mid[2], mid[0]));
    expect(mid[2], greaterThan(mid[3]));
    expect((mid[3] - mid[4]).abs(), lessThan(4));
    expect(await sample(1), everyElement(greaterThan(250)));
  });

  testWidgets(
    'page recedes around its center and releases the raster at rest',
    (tester) async {
      const page = ValueKey('page');
      Future<void> pump(double p, {bool reduced = false}) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: AxonBackdrop(
              progress: p,
              child: const ColoredBox(key: page, color: Colors.white),
            ),
          ),
        );
        final raster = tester.widget<SnapshotWidget>(
          find.byType(SnapshotWidget),
        );
        expect(raster.controller.allowSnapshotting, !reduced && p > 0 && p < 1);
      }

      await pump(0);
      final size = tester.getSize(find.byKey(page));
      final center = tester.getCenter(find.byKey(page));
      for (final p in [.25, .5, .75, 1.0, .5, 0.0]) {
        await pump(p);
        final top = tester.getTopLeft(find.byKey(page));
        expect(top.dx, closeTo(size.width * .02 * p, .01));
        expect(top.dy, closeTo(size.height * .02 * p, .01));
        expect(tester.getCenter(find.byKey(page)), center);
      }
      await pump(.5, reduced: true);
      expect(tester.getTopLeft(find.byKey(page)), Offset.zero);
    },
  );

  testWidgets(
    'identical details soften earlier at the left and recover on reversal',
    (tester) async {
      final key = GlobalKey();
      Future<List<int>> peaks(double progress) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: const MediaQueryData(),
              child: AxonBackdrop(
                progress: progress,
                child: const ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: SizedBox(
                      height: 12,
                      width: double.infinity,
                      child: ColoredBox(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await tester.runAsync(() => boundary.toImage());
        final bytes = await tester.runAsync(() => image!.toByteData());
        final w = image!.width;
        final row = image.height ~/ 2;
        image.dispose();
        return [
          for (final x in [.15, .5, .85])
            bytes!.getUint8(4 * (row * w + (x * w).floor())),
        ];
      }

      expect(await peaks(0), everyElement(255));
      final mid = await peaks(.5);
      expect(mid[0], lessThan(mid[1]));
      expect(mid[1], lessThan(mid[2]));
      expect(mid[2], lessThan(230));
      expect(await peaks(1), everyElement(lessThan(mid[0])));
      expect(await peaks(.5), mid);
      expect(await peaks(0), everyElement(255));
    },
  );
}
