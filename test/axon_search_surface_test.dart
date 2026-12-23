import 'package:cortex/axon/content.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final theme in ['light', 'dark']) {
    testWidgets('Axon keeps one painted search surface in both directions ($theme)', (tester) async {
      final original = AppColors.currentTheme;
      AppColors.currentTheme = theme;
      addTearDown(() => AppColors.currentTheme = original);
      final query = TextEditingController();
      final focus = FocusNode();
      addTearDown(query.dispose);
      addTearDown(focus.dispose);
      const key = ValueKey('capture');
      var closed = 0;
      var cancelled = 0;

      Future<void> frame(double t, {bool active = true, bool selecting = false}) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme == 'light' ? ThemeData.light() : ThemeData.dark(),
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 284,
                child: AxonSearchControl(
                  animation: AlwaysStoppedAnimation<double>(t),
                  active: active,
                  selecting: selecting,
                  controller: query,
                  focusNode: focus,
                  hint: 'Search',
                  onChanged: (_) {},
                  onClose: () {
                    closed++;
                    focus.unfocus();
                    query.clear();
                  },
                  onCancelSelection: () => cancelled++,
                ),
              ),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.byType(IconButton), findsOneWidget);
        expect(tester.getCenter(find.byType(IconButton)).dx, 260);
        expect(tester.getSize(find.byType(IconButton)), const Size.square(48));
        if (focus.hasFocus) return;
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        final image = (await tester.runAsync(() => boundary.toImage()))!;
        final pixels = (await tester.runAsync(() => image.toByteData()))!;
        // Sample above the icon, inside the circular cap, away from its edge.
        final offset = (6 * image.width + 260) * 4;
        final expected = CortexGlass.panel.toARGB32();
        for (var channel = 0; channel < 3; channel++) {
          final value = (expected >> (16 - 8 * channel)) & 255;
          expect(pixels.getUint8(offset + channel), closeTo(value, 2));
        }
        expect(pixels.getUint8(offset + 3), 255);
        image.dispose();
      }

      await frame(0, active: false);
      final editor = tester.state(find.byType(TextField));
      for (final t in [.12, .33, .5, .75, 1.0, .8, .48, .25, .65, 1.0]) {
        await frame(t);
        expect(tester.state(find.byType(TextField)), same(editor));
      }
      await frame(0, active: false, selecting: true);
      await tester.tap(find.byType(IconButton));
      expect(cancelled, 1);
      await tester.pumpAndSettle();
      await frame(0, active: false);
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      // Reverse while opening without waiting for the transition to settle.
      await tester.pumpAndSettle();
      await frame(.45);
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(closed, 1);
      expect(focus.hasFocus, isFalse);
    });
  }
}
