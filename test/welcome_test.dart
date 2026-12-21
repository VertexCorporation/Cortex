import 'package:cortex/sheet_motion.dart';
import 'package:cortex/startup/face.dart';
import 'package:cortex/startup/welcome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

PredictiveBackEvent _edge(double progress) => PredictiveBackEvent.fromMap({
  'progress': progress,
  'touchOffset': [1.0, 160.0],
  'swipeEdge': 0,
});

void main() {
  testWidgets(
    'Typed email survives keyboard, privacy pose, cancelled preview, drag down',
    (tester) async {
      final nav = GlobalKey<NavigatorState>();
      final observer = SheetBackObserver();
      final motion = WelcomeMotion();
      addTearDown(motion.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          navigatorKey: nav,
          navigatorObservers: [observer],
          home: const Scaffold(),
        ),
      );
      final route = WelcomeRoute(
        (_) => Welcome(
          motion: motion,
          intro: 'Hi',
          invitation: 'Welcome',
          busy: false,
          form: WelcomeFields(
            motion: motion,
            emailLabel: 'Email',
            passwordLabel: 'Password',
            forgot: 'Reset',
            login: 'Submit',
            invalidEmail: 'Invalid',
            emptyPassword: 'Missing',
            error: null,
            busy: false,
            reset: () {},
            changed: () {},
            submit: (_, _) {},
          ),
        ),
      );
      nav.currentState!.push(route);
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, 'a@example.org');
      await tester.pump();
      expect(motion.pose, Expression.email);
      tester.view.viewInsets = const FakeViewPadding(bottom: 310);
      await tester.pumpAndSettle();
      expect(find.text('a@example.org'), findsOneWidget);
      await tester.tap(fields.last);
      await tester.pumpAndSettle();
      expect(motion.pose, Expression.private);
      await tester.tap(find.text('Submit'));
      await tester.pump();
      expect(motion.pose, Expression.surprised);
      tester.view.resetViewInsets();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(observer.handleStartBackGesture(_edge(0)), isTrue);
      observer.handleUpdateBackGestureProgress(_edge(.6));
      await tester.pump();
      expect(route.animation!.value, lessThan(.6));
      observer.handleCancelBackGesture();
      await tester.pumpAndSettle();
      expect(route.animation!.value, 1);
      expect(find.text('a@example.org'), findsOneWidget);
      await tester.dragFrom(
        tester.getTopLeft(find.byKey(const ValueKey('welcome-panel'))) +
            const Offset(150, 14),
        const Offset(0, 320),
      );
      await tester.pumpAndSettle();
      expect(nav.currentState!.canPop(), isFalse);
    },
  );
  testWidgets(
    'Predictive back commits ordinary modal sheets and respects locked sheets',
    (tester) async {
      final nav = GlobalKey<NavigatorState>();
      final observer = SheetBackObserver();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          navigatorKey: nav,
          navigatorObservers: [observer],
          home: const Scaffold(),
        ),
      );
      for (final allow in [true, false]) {
        showModalBottomSheet<void>(
          context: nav.currentState!.overlay!.context,
          isDismissible: allow,
          builder: (_) => const SizedBox(height: 200),
        );
        await tester.pumpAndSettle();
        expect(observer.handleStartBackGesture(_edge(0)), allow);
        if (allow) {
          observer.handleUpdateBackGestureProgress(_edge(.45));
          observer.handleCommitBackGesture();
        } else {
          nav.currentState!.pop();
        }
        await tester.pumpAndSettle();
        expect(nav.currentState!.canPop(), isFalse);
        expect(nav.currentState!.userGestureInProgress, isFalse);
      }
    },
  );
}
