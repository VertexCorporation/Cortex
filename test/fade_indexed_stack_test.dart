import 'package:cortex/stack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _DependentScreen extends StatefulWidget {
  const _DependentScreen();

  @override
  State<_DependentScreen> createState() => _DependentScreenState();
}

class _DependentScreenState extends State<_DependentScreen> {
  @override
  Widget build(BuildContext context) {
    // Register an inherited dependency like real screens do for sizing,
    // keyboard insets, theme, and localization.
    MediaQuery.sizeOf(context);
    return const Text('screen');
  }
}

Widget _host(int index) {
  return MaterialApp(
    home: Scaffold(
      body: FadeIndexedStack(
        index: index,
        duration: Duration.zero,
        children: [const _DependentScreen(), const Text('other screen')],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'Library to Space waits for Axon then fades on first and repeat visits',
    (tester) async {
      final cover = AnimationController(vsync: tester, value: 1);
      addTearDown(cover.dispose);
      Widget host(int index) => MaterialApp(
        home: FadeIndexedStack(
          index: index,
          cover: cover,
          transient: const {1},
          children: const [Text('Library'), Text('Space')],
        ),
      );
      double opacity(String title) => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text(title),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      await tester.pumpWidget(host(0));
      for (var i = 0; i < 2; i++) {
        cover.value = 1;
        await tester.pumpWidget(host(1));
        await tester.pump(const Duration(milliseconds: 210));
        expect(find.text('Space'), findsNothing);
        cover.value = 0;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(opacity('Space'), inExclusiveRange(0, 1));
        expect(opacity('Library'), inExclusiveRange(0, 1));
        await tester.pump(const Duration(milliseconds: 100));
        expect(opacity('Space'), 1);
        await tester.pumpWidget(host(0));
        await tester.pumpAndSettle();
      }
    },
  );
  testWidgets('screen state and inherited dependencies survive tab switches', (
    tester,
  ) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    expect(find.text('other screen', skipOffstage: false), findsNothing);
    final originalState = tester.state<_DependentScreenState>(
      find.byType(_DependentScreen),
    );

    await tester.pumpWidget(_host(1));
    await tester.pumpAndSettle();
    expect(find.text('other screen'), findsOneWidget);
    expect(
      tester.state<_DependentScreenState>(find.byType(_DependentScreen)),
      same(originalState),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    expect(
      tester.state<_DependentScreenState>(find.byType(_DependentScreen)),
      same(originalState),
    );
    expect(tester.takeException(), isNull);
  });
}
