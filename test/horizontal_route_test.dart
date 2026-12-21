import 'package:cortex/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('Horizontal push and pop retrace each other in $direction', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: const SizedBox.expand(),
        ),
      );
      const page = SizedBox.expand(key: ValueKey('page'));
      final target = find.byWidget(page);
      final width = tester.getSize(find.byType(Navigator)).width;
      final sign = direction == TextDirection.ltr ? 1 : -1;
      double x() => tester.getTopLeft(target).dx;
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: target, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      final result = key.currentState!.push(SlideRightRoute<int>(page: page));
      await tester.pump();
      await tester.pump();
      expect(x(), sign * width);
      expect(opacity(), 0);
      const step = Duration(milliseconds: 50);
      final samples = <(double, double)>[];
      for (var i = 1; i < 5; i++) {
        await tester.pump(step);
        expect(
          x() * sign,
          closeTo(width * (1 - Curves.easeOutCubic.transform(i / 5)), 0.01),
        );
        expect(opacity(), closeTo(Curves.easeInOut.transform(i / 5), 0.001));
        expect(tester.getTopLeft(target).dy, 0);
        samples.add((x(), opacity()));
      }
      await tester.pump(step);
      expect(x(), 0);
      expect(opacity(), 1);
      key.currentState!.pop(42);
      await tester.pump();
      for (final sample in samples.reversed) {
        await tester.pump(step);
        expect(x(), closeTo(sample.$1, 0.01));
        expect(opacity(), closeTo(sample.$2, 0.001));
      }
      await tester.pump(step);
      await tester.pumpAndSettle();
      expect(target, findsNothing);
      expect(await result, 42);
    });
  }
}
