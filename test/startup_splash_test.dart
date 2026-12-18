import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cortex/brand/mascot.dart';
import 'package:cortex/startup/splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every shuffled round shows seven looks with no adjacent repeat', () {
    expect(StartupLook.values, hasLength(7));
    expect(StartupLook.values, contains(StartupLook.sparkle));
    for (var seed = 0; seed < 32; seed++) {
      final deck = StartupDeck(math.Random(seed));
      var previous = StartupLook.plain;
      for (var round = 0; round < 10; round++) {
        final seen = <StartupLook>{if (round == 0) previous};
        for (var i = seen.length; i < 7; i++) {
          final next = deck.next(previous);
          expect(next, isNot(previous));
          seen.add(next);
          previous = next;
        }
        expect(seen, unorderedEquals(StartupLook.values));
      }
    }
  });

  Widget host(VoidCallback done, {bool ready = false, bool reduced = false}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: CortexStartupSplash(ready: ready, onComplete: done),
      );

  CortexSplashPainter painter(WidgetTester t) => t
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((widget) => widget.painter)
      .whereType<CortexSplashPainter>()
      .single;

  final step = CortexStartupSplash.turnDuration + const Duration(milliseconds: 1);

  for (final readyAtStart in [true, false]) {
    testWidgets('always lands on a held smile, ready at start: $readyAtStart',
        (t) async {
      var calls = 0;
      void done() => calls++;
      await t.pumpWidget(host(done, ready: readyAtStart));
      expect(painter(t).from, StartupLook.plain);
      if (!readyAtStart) {
        for (var i = 0; i < 16; i++) {
          final prior = painter(t);
          await t.pump(step);
          expect(painter(t).from, prior.to);
          expect(painter(t).clockwise, !prior.clockwise);
          expect(calls, 0);
        }
        await t.pump(const Duration(milliseconds: 180));
        final target = painter(t).to;
        await t.pumpWidget(host(done, ready: true));
        expect(painter(t).to, target);
      }
      final alreadySmiling = painter(t).to == StartupLook.smile;
      await t.pump(step);
      if (!alreadySmiling) await t.pump(step);
      expect(painter(t).to, StartupLook.smile);
      expect(painter(t).progress.value, 1);
      await t.pump(CortexStartupSplash.smileHold - const Duration(milliseconds: 1));
      expect(calls, 0);
      await t.pump(const Duration(milliseconds: 2));
      await t.pump(const Duration(seconds: 3));
      expect(calls, 1);
    });
  }

  testWidgets('reduced motion still respects app readiness', (t) async {
    var calls = 0;
    await t.pumpWidget(host(() => calls++, reduced: true));
    expect(calls, 0);
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(host(() => calls++, reduced: true, ready: true));
    expect(calls, 1);
  });

  testWidgets('thinking stops on idle, including regeneration', (t) async {
    Widget mark(CortexPose pose) => MediaQuery(
      data: const MediaQueryData(),
      child: Center(
        child: CortexMascot(size: 16, color: Colors.white, pose: pose),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await t.pumpWidget(mark(CortexPose.thinking));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.getSize(find.byType(CortexMascot)), const Size.square(16));
      expect(find.byType(CortexStartupSplash), findsNothing);
      await t.pumpWidget(mark(CortexPose.idle));
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('filtered SVG retains transparent eyes on either theme', (t) async {
    for (final color in [Colors.black, Colors.white]) {
      final key = GlobalKey();
      await t.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: SvgPicture.string(
              File('assets/cortex.svg').readAsStringSync(),
              width: 120,
              height: 120,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = (await image.toByteData())!;
        int alpha(int x) => bytes.getUint8((57 * 120 + x) * 4 + 3);
        expect(alpha(45), 0);
        expect(alpha(74), 0);
        expect(alpha(60), 255);
        image.dispose();
      });
    }
  });

  test('native first frame matches the Flutter mascot', () async {
    final codec = await ui.instantiateImageCodec(
      File('assets/startup/white.png').readAsBytesSync(),
    );
    final native = (await codec.getNextFrame()).image;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(4);
    CortexSplashPainter(
      const AlwaysStoppedAnimation(0),
      from: StartupLook.plain,
      to: StartupLook.glasses,
      clockwise: true,
    )
        .paint(canvas, const Size.square(184));
    final picture = recorder.endRecording();
    final flutter = await picture.toImage(736, 736);
    final a = (await native.toByteData())!;
    final b = (await flutter.toByteData())!;
    var diff = 0;
    for (var i = 0; i < a.lengthInBytes; i += 4) {
      // Compare the visible red channel composited over charcoal.
      int red(ByteData bytes) => bytes.getUint8(i) +
          (10 * (255 - bytes.getUint8(i + 3)) / 255).round();
      diff += (red(a) - red(b)).abs();
    }
    expect(diff / (736 * 736), lessThan(1));
    native.dispose();
    flutter.dispose();
    picture.dispose();
    codec.dispose();
  });

  if (const bool.fromEnvironment('EXPORT_SPLASH')) {
    test('render Flutter startup frames for motion review', () async {
      final dir = Directory('build/brand')..createSync(recursive: true);
      final deck = StartupDeck(math.Random(42));
      final looks = [StartupLook.plain];
      for (var i = 0; i < 6; i++) {
        looks.add(deck.next(looks.last));
      }
      if (looks.last != StartupLook.smile) looks.add(StartupLook.smile);
      for (var i = 0; i <= (looks.length - 1) * 30 + 20; i++) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(3);
        canvas.drawColor(CortexStartupSplash.background, BlendMode.src);
        final turns = i * 1000 / 60 / CortexStartupSplash.turnDuration.inMilliseconds;
        final index = math.min(turns.floor(), looks.length - 2);
        CortexSplashPainter(
          AlwaysStoppedAnimation((turns - index).clamp(0.0, 1.0).toDouble()),
          from: looks[index],
          to: looks[index + 1],
          clockwise: index.isEven,
        )
            .paint(canvas, const Size.square(184));
        final picture = recorder.endRecording();
        final image = await picture.toImage(552, 552);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        File('${dir.path}/$i.png').writeAsBytesSync(bytes.buffer.asUint8List());
        image.dispose();
        picture.dispose();
      }
    });
  }
}
