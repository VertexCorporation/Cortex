import 'package:cortex/axon/inbox/tile/mobile_title.dart';
import 'package:cortex/axon/transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Axon blurs the full screen while only the panel moves', (tester) async {
    for (final t in [0.0, 0.5, 1.0, 0.5, 0.0]) {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(),
        child: AxonTransition(progress: t, child: const SizedBox.expand()),
      ));
      final filter = find.byType(BackdropFilter);
      expect(tester.getTopLeft(filter), Offset.zero);
      expect(tester.widget<BackdropFilter>(filter).enabled, t > 0);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity,
          closeTo(t, 0.002));
      expect(tester.getTopLeft(find.byType(SizedBox)).dx, closeTo(-800 * .38 * (1 - t), .01));
    }
  });

  testWidgets('star is visible and reversible even on a long active title', (tester) async {
    for (final starred in [false, true, false]) {
      await tester.pumpWidget(MaterialApp(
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
      ));
      expect(find.byIcon(Icons.star_rounded), starred ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
