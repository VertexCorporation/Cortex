import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cortex/settings/sections/memory_archive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import "package:cortex/chat/messages/markup.dart";

import "dart:ui" as ui;

import 'package:cortex/chat/providers/memory.dart';
import 'package:cortex/notifications/preferences.dart';
import 'package:cortex/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('device memory needs consent, merges once and survives restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cortex_user_portable_memory': '["old","new","old"]',
      'cortex_user_custom_instruction': 'old prompt',
    });
    final m = UserMemoryProvider();
    await tester.pumpAndSettle();
    expect(m.canRestore, isTrue);
    expect(m.memoryList, isEmpty);
    await m.addMemory('new');
    await m.updateCustomInstruction('current');
    await m.restoreLegacy(m.generation - 1);
    expect(m.memoryList, ['new']);
    await m.restoreLegacy(m.generation);
    expect(m.memoryList, ['new', 'old']);
    expect(m.customInstruction, 'current\n\nold prompt');
    expect(m.canRestore, isFalse);
    await m.clearMemory();
    m.dispose();
    final next = UserMemoryProvider();
    await tester.pumpAndSettle();
    expect(next.memoryList, isEmpty);
    expect(next.canRestore, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'cortex_user_portable_memory',
      ),
      isNotNull,
    );
    next.dispose();
  });
  testWidgets('claimed device data cannot move to another UID', (tester) async {
    SharedPreferences.setMockInitialValues({
      'cortex_legacy_memory_owner': 'another',
      'cortex_user_portable_memory': 'red\nblue',
    });
    final m = UserMemoryProvider();
    await tester.pumpAndSettle();
    await m.restoreLegacy(m.generation);
    expect(m.memoryList, isEmpty);
    m.dispose();
  });
  testWidgets('line based legacy data is preserved beyond current limits', (
    tester,
  ) async {
    final long = 'x' * 2100;
    SharedPreferences.setMockInitialValues({
      'cortex_user_portable_memory': 'red\n$long',
    });
    final m = UserMemoryProvider();
    await tester.pumpAndSettle();
    await m.restoreLegacy(m.generation);
    expect(m.memoryList, ['red', long]);
    m.dispose();
  });
  test('memory ZIP ignores other data and rejects chat archives', () async {
    final zip = Archive()
      ..addFile(ArchiveFile.string('conversations.json', '["private"]'));
    Future<String> read() =>
        readMemoryZip(Uint8List.fromList(ZipEncoder().encode(zip)!));
    await expectLater(read(), throwsStateError);
    zip.addFile(
      ArchiveFile.string(
        'export/memories.json',
        '{"savedMemories":[{"text":"green"}]}',
      ),
    );
    expect(parseFacts(await read()), ['green']);
  });

  test('exported bullet lists exclude fences and preserve facts', () {
    expect(parseFacts('```text\n- red\n• blue\n1. green\n```'), [
      'red',
      'blue',
      'green',
    ]);
  });
  testWidgets(
    'manual and imported facts persist while automatic writes are off',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final memory = UserMemoryProvider();
      await tester.pumpAndSettle();
      expect(memory.ready, isTrue);
      await memory.configure(auto: false, history: true);
      await memory.addMemory('hidden', source: 'chat', chat: 'a');
      await memory.addMemory('manual');
      await memory.addMemory('imported', source: 'import', platform: 'Claude');
      await memory.addMemory('imported', source: 'import', platform: 'Claude');
      memory.dispose();
      final restored = UserMemoryProvider();
      await tester.pumpAndSettle();
      expect(restored.memoryList, ['manual', 'imported']);
      expect(restored.details('imported')?['platform'], 'Claude');
      expect(restored.past, isTrue);
      expect(restored.automatic, isFalse);
      await restored.clearMemory();
      expect(restored.memoryList, isEmpty);
      expect(restored.details('imported'), isNull);
      restored.dispose();
    },
  );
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
