import "package:cortex/chat/messages/markup.dart";

import "dart:ui" as ui;

import 'package:cortex/chat/providers/memory.dart';
import 'package:cortex/notifications/preferences.dart';
import 'package:cortex/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('markup eraser only clears ink unless removing pixels', () async {
    for (final remove in [false, true]) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(Colors.white, BlendMode.src);
      final stroke = Stroke(Tool.pen, Colors.blue, .6, const Offset(.5, .5));
      final eraser = Stroke(
        Tool.eraser,
        Colors.black,
        .2,
        const Offset(.5, .5),
      );
      MarkupPainter([
        stroke,
        eraser,
      ], remove: remove).paint(canvas, const Size(100, 100));
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 100);
      final rgba = await image.toByteData();
      expect(rgba!.getUint8((50 * 100 + 50) * 4 + 3), remove ? 0 : 255);
      expect(rgba.getUint8((50 * 100 + 70) * 4), lessThan(255));
      image.dispose();
      picture.dispose();
    }
  });
  test('task preference is independent of non-task delivery', () {
    final prefs = NoticePolicy({'tasks': false});
    expect(prefs.permits(DateTime(2026), task: true), isFalse);
    expect(prefs.permits(DateTime(2026)), isTrue);
  });

  test('overnight quiet hours are start inclusive and end exclusive', () {
    expect(inQuietHours(1380, 1380, 480), isTrue);
    expect(inQuietHours(1, 1380, 480), isTrue);
    expect(inQuietHours(480, 1380, 480), isFalse);
    expect(inQuietHours(300, 300, 300), isFalse);
    expect(inQuietHours(700, 600, 740), isTrue);
  });
  test('memory exports, saved facts and plain text parse without ingesting archives', () {
    expect(parseFacts('{"version":1,"memories":["one","two"]}'), [
      'one',
      'two',
    ]);
    expect(parseFacts('{"saved_memories":[{"content":"one"}]}'), ['one']);
    expect(parseFacts('one\r\ntwo'), ['one', 'two']);
    expect(
      () => parseFacts('{"version":2,"memories":[]}'),
      throwsFormatException,
    );
    expect(() => parseFacts('[{"messages":[]}]'), throwsFormatException);
  });
  testWidgets('swaps interpolate both directions', (tester) async {
    Widget build(double h) => MaterialApp(
      home: Align(
        child: CortexSwap(
          child: SizedBox(key: ValueKey(h), width: 120, height: h),
        ),
      ),
    );
    await tester.pumpWidget(build(50));
    for (final h in [150.0, 50.0]) {
      await tester.pumpWidget(build(h));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getSize(find.byType(CortexSwap)).height,
        inExclusiveRange(50, 150),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(CortexSwap)).height, h);
    }
  });
}
