import 'package:cortex/routes.dart';
import 'package:cortex/sheet_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

PredictiveBackEvent _edge(double progress) => PredictiveBackEvent.fromMap({
  'progress': progress,
  'touchOffset': [1.0, 160.0],
  'swipeEdge': 0,
});

void main() {
  testWidgets('Ordinary Android push and pop keep the Material fade', (
    tester,
  ) async {
    const transitions = CortexAndroidPageTransitionsBuilder();
    const original = PredictiveBackPageTransitionsBuilder();
    expect(transitions.transitionDuration, original.transitionDuration);
    expect(transitions.reverseTransitionDuration, original.reverseTransitionDuration);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        theme: ThemeData(
          platform: TargetPlatform.android,
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {TargetPlatform.android: transitions},
          ),
        ),
        home: const Scaffold(),
      ),
    );
    const page = SizedBox.expand(key: ValueKey('ordinary settings'));
    final target = find.byWidget(page);
    final width = tester.getSize(find.byType(Navigator)).width;
    void checkFade() {
      final fades = tester.widgetList<FadeTransition>(
        find.ancestor(of: target, matching: find.byType(FadeTransition)),
      );
      expect(fades.map((f) => f.opacity.value), contains(inExclusiveRange(0, 1)));
      expect(tester.getTopLeft(target).dx, inInclusiveRange(0.0, width * .25));
    }

    key.currentState!.push(MaterialPageRoute<void>(builder: (_) => page));
    await tester.pump();
    await tester.pump(original.transitionDuration ~/ 10);
    checkFade();
    await tester.pumpAndSettle();
    key.currentState!.pop();
    await tester.pump();
    await tester.pump(original.reverseTransitionDuration ~/ 2);
    checkFade();
    await tester.pumpAndSettle();
    expect(target, findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets('Page tracks, cancels and resumes back in $direction', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      final observer = SheetBackObserver();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          navigatorObservers: [observer],
          theme: ThemeData(
            platform: TargetPlatform.android,
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: CortexAndroidPageTransitionsBuilder(),
              },
            ),
          ),
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: const Scaffold(),
        ),
      );
      final nav = key.currentState!;
      expect(observer.handleStartBackGesture(_edge(0)), isFalse);
      const page = SizedBox.expand(key: ValueKey('settings'));
      final target = find.byWidget(page);
      final width = tester.getSize(find.byType(Navigator)).width;
      final sign = direction == TextDirection.ltr ? 1 : -1;
      double expected(double p) =>
          .25 * (1 - Curves.easeInOutCubicEmphasized.transform(1 - p));
      double offset() => sign * tester.getTopLeft(target).dx / width;

      nav.push(MaterialPageRoute<void>(builder: (_) => page));
      await tester.pumpAndSettle();
      expect(observer.handleStartBackGesture(_edge(0)), isTrue);
      for (final p in [.25, .72, .36]) {
        observer.handleUpdateBackGestureProgress(_edge(p));
        await tester.pump();
        expect(offset(), closeTo(expected(p), .001));
        expect(tester.getRect(target).width, closeTo(width, .01));
      }
      observer.handleCancelBackGesture();
      await tester.pumpAndSettle();
      expect(offset(), closeTo(0, .001));
      expect(nav.userGestureInProgress, isFalse);

      expect(observer.handleStartBackGesture(_edge(0)), isTrue);
      observer.handleUpdateBackGestureProgress(_edge(.6));
      await tester.pump();
      observer.handleCommitBackGesture();
      await tester.pump();
      expect(offset(), closeTo(expected(.6), .001));
      await tester.pump(const Duration(milliseconds: 40));
      expect(offset(), greaterThan(expected(.6)));
      await tester.pumpAndSettle();
      expect(target, findsNothing);
      expect(nav.canPop(), isFalse);
      expect(nav.userGestureInProgress, isFalse);

      nav.push(MaterialPageRoute<void>(
        builder: (_) => const PopScope<void>(canPop: false, child: page),
      ));
      await tester.pumpAndSettle();
      expect(observer.handleStartBackGesture(_edge(0)), isFalse);
    });
  }
}
