import 'dart:ui' as ui;

import 'package:cortex/design.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/routes.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('sidebar only pins with enough space for both panes', () {
    for (final width in [360.0, 600.0, 840.0, 1200.0]) {
      expect(SidebarPane.fits(Size(width, 900)), width == 1200);
      expect(SidebarPane.fits(Size(width, 480)), isFalse);
      if (SidebarPane.fits(Size(width, 900))) {
        expect(
          width - CortexDesign.drawerWidth(width) - 1,
          greaterThanOrEqualTo(CortexDesign.readingWidth),
        );
      }
    }
  });
  testWidgets('native inset frames are consumed once in both directions', (
    tester,
  ) async {
    for (final height in [0.0, 45.0, 120.0, 300.0, 180.0, 0.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: height)),
          child: KeyboardInset(
            child: KeyboardInset(
              child: Builder(
                builder: (context) {
                  expect(KeyboardInset.heightOf(context), height);
                  expect(MediaQuery.viewInsetsOf(context).bottom, 0);
                  return const SizedBox.expand(key: ValueKey('body'));
                },
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('body'))).height,
        600 - height,
      );
    }
  });

  testWidgets('system brightness is live until an explicit palette is chosen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    final provider = ThemeProvider('system');
    addTearDown(provider.dispose);
    expect(provider.currentTheme, 'light');
    platform.platformBrightnessTestValue = Brightness.dark;
    expect(AppColors.currentTheme, 'dark');
    final write = provider.changeTheme('light');
    expect(AppColors.currentTheme, 'light');
    await write;
    platform.platformBrightnessTestValue = Brightness.dark;
    expect(provider.currentTheme, 'light');
  });

  testWidgets('iOS edge drag pops a horizontal route', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: const Scaffold(),
      ),
    );
    nav.currentState!.push(
      SlideRightRoute<void>(page: const Scaffold(body: Text('next'))),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(1, 200), const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(find.text('next'), findsNothing);
  });

  testWidgets('dialog stays mounted through barrier, back and button fades', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Scaffold()),
    );
    for (final action in ['barrier', 'back', 'button']) {
      showCortexDialog<void>(
        context: nav.currentContext!,
        builder: (context) => Dialog(
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('close'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (action == 'barrier') {
        await tester.tapAt(const Offset(10, 10));
      } else if (action == 'back') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.text('close'));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.byType(Dialog),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    }
  });

  for (final surface in [Colors.white, Colors.black]) {
    testWidgets(
      'fog respects curved borders, scroll extents and resize on $surface',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        const key = ValueKey('pixel');
        Future<Color> sample(int x, int y) async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          final image = boundary.toImageSync();
          final bytes = (await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          image.dispose();
          final i = 4 * (100 * y + x);
          return Color.fromARGB(
            bytes.getUint8(i + 3),
            bytes.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
        }

        Future<void> draw(double height, double stroke) async {
          await tester.pumpWidget(
            MaterialApp(
              scrollBehavior: const CortexScrollBehavior(),
              home: Center(
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox.square(
                    dimension: 100,
                    child: FogSurface.framed(
                      color: surface,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          width: stroke,
                          color: const Color(0xffff0000),
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ScrollFog(
                        scrollController: controller,
                        topFogHeight: 30,
                        bottomFogHeight: 30,
                        child: SingleChildScrollView(
                          controller: controller,
                          child: SizedBox(
                            width: 100,
                            height: height,
                            child: const ColoredBox(color: Color(0xff00ff00)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await draw(300, 3);
        expect(await sample(50, 1), const Color(0xffff0000));
        expect(await sample(50, 98), const Color(0xffff0000));
        expect(await sample(0, 0), Colors.transparent);
        expect(await sample(50, 5), const Color(0xff00ff00));
        expect(await sample(50, 95), isNot(const Color(0xff00ff00)));
        expect(controller.position.viewportDimension, 94);
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(await sample(50, 5), isNot(const Color(0xff00ff00)));
        expect(await sample(50, 95), const Color(0xff00ff00));
        await draw(88, 6);
        expect(controller.position.viewportDimension, 88);
        expect(controller.position.maxScrollExtent, 0);
        expect(await sample(50, 4), const Color(0xffff0000));
        expect(await sample(50, 7), const Color(0xff00ff00));
        expect(await sample(50, 92), const Color(0xff00ff00));
      },
    );
  }

  testWidgets('RTL fog exposes translucent fill only at the hidden edge', (
    tester,
  ) async {
    const key = ValueKey('rtl-strip');
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Future<int> alpha(int x) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final image = boundary.toImageSync();
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      image.dispose();
      return bytes.getUint8(4 * (100 * 20 + x) + 3);
    }

    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const CortexScrollBehavior(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 100,
                height: 40,
                child: FogSurface.framed(
                  color: const Color(0x800000ff),
                  shape: const RoundedRectangleBorder(
                    side: BorderSide(width: 4),
                    borderRadius: BorderRadiusDirectional.only(
                      topStart: Radius.circular(16),
                    ),
                  ),
                  child: ScrollFogHorizontal(
                    scrollController: controller,
                    startFogWidth: 8,
                    endFogWidth: 32,
                    child: SingleChildScrollView(
                      controller: controller,
                      scrollDirection: Axis.horizontal,
                      child: const SizedBox(
                        width: 240,
                        child: ColoredBox(color: Colors.green),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.position.viewportDimension, 92);
    expect(await alpha(2), 255);
    expect(await alpha(4), inInclusiveRange(128, 136));
    expect(await alpha(20), inExclusiveRange(170, 220));
    expect(await alpha(95), 255);
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(await alpha(4), 255);
    expect(await alpha(84), 255);
    expect(await alpha(95), inExclusiveRange(128, 155));
    expect(await alpha(97), 255);
  });
}
