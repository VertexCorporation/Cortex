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
  test('each launch samples distinct costumes between plain and smile', () {
    final seen = <StartupLook>{};
    for (var i = 0; i < 32; i++) {
      final looks = startupLooks(math.Random(i));
      expect(looks.first, StartupLook.plain);
      expect(looks.last, StartupLook.smile);
      expect(looks.length, 5);
      expect(looks.toSet().length, looks.length);
      seen.addAll(looks);
    }
    expect(seen, containsAll(StartupLook.values));
  });

  Widget host(VoidCallback done, {bool ready = false, bool reduced = false}) =>
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: CortexStartupSplash(ready: ready, onComplete: done),
      );

  testWidgets('holds the last frame until ready and completes once', (t) async {
    var calls = 0;
    void done() => calls++;
    await t.pumpWidget(host(done));
    await t.pump(const Duration(seconds: 4));
    expect(calls, 0);
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(host(done, ready: true));
    await t.pumpWidget(host(done, ready: true));
    expect(calls, 1);
  });

  testWidgets('readiness never cuts short the welcome', (t) async {
    var calls = 0;
    await t.pumpWidget(host(() => calls++, ready: true));
    await t.pump(const Duration(milliseconds: 1200));
    expect(calls, 0);
    await t.pump(const Duration(seconds: 2));
    expect(calls, 1);
  });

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
    CortexSplashPainter(const AlwaysStoppedAnimation(0), startupLooks())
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
      final looks = startupLooks(math.Random(42));
      for (var i = 0; i <= 180; i++) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(3);
        canvas.drawColor(CortexStartupSplash.background, BlendMode.src);
        final progress = (i * 1000 / 60 / CortexStartupSplash.duration.inMilliseconds)
            .clamp(0.0, 1.0).toDouble();
        CortexSplashPainter(AlwaysStoppedAnimation(progress), looks)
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
