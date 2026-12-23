import 'package:cortex/axon/inbox/tile/mobile_title.dart';
import 'package:cortex/axon/transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Axon keeps the blur full screen as the body slides', (
    tester,
  ) async {
    const panel = ValueKey('panel');
    for (final t in [0.0, 0.5, 1.0, 0.5, 0.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AxonBackdrop(progress: t, child: const SizedBox.expand()),
                AxonTransition(
                  progress: t,
                  surface: Colors.black,
                  child: const AxonBody(child: SizedBox.expand(key: panel)),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final filter = find.descendant(
        of: find.byType(AxonBackdrop),
        matching: find.byType(ImageFiltered),
      );
      final viewport = tester.getRect(find.byType(Stack));
      expect(tester.getRect(filter), viewport);
      expect(tester.widget<ImageFiltered>(filter).enabled, t > 0);
      if (t == 0) {
        expect(find.byKey(panel), findsNothing);
      } else {
        expect(
          tester.getTopLeft(find.byKey(panel)).dx,
          closeTo(-viewport.width * .30 * (1 - t), .01),
        );
      }
    }
  });

  testWidgets('pin is visible and reversible even on a long active title', (
    tester,
  ) async {
    for (final starred in [false, true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 120,
              child: AxonMobileTitle(
                title: 'A very long conversation title',
                active: true,
                starred: starred,
                color: Colors.black,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byIcon(Icons.push_pin),
        starred ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
