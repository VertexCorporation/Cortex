import 'package:cortex/chat/screen/widgets/playback_slider.dart';
import 'package:cortex/counted_field.dart';
import 'package:cortex/design.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('notice replacement waits for exit and keeps only the latest', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    final service = IntrovertNotificationService(navigatorKey: nav);
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    service.showNotification(message: 'First');
    await tester.pumpAndSettle();
    service.showNotification(message: 'Second');
    service.showNotification(message: 'Third');
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Third'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsNothing);
    expect(find.text('Third'), findsOneWidget);
    service.dismissCurrentNotification();
    await tester.pumpAndSettle();
    service.showNotification(message: 'Early');
    service.showNotification(message: 'Latest');
    await tester.pumpAndSettle();
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Early'), findsNothing);
    service.dismissCurrentNotification();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'a single keyboard metric jump is bridged while native frames stay exact',
    (tester) async {
      const key = ValueKey('body');
      Future<void> inset(double height) => tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: height)),
          child: const KeyboardInset(
            smoothJumps: true,
            child: SizedBox.expand(key: key),
          ),
        ),
      );
      double height() => tester.getSize(find.byKey(key)).height;
      await inset(0);
      await inset(300);
      await tester.pump(const Duration(milliseconds: 90));
      expect(height(), inExclusiveRange(300, 600));
      await tester.pumpAndSettle();
      expect(height(), 300);
      await inset(220);
      expect(height(), 380);
      await inset(0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(height(), inExclusiveRange(380, 600));
      await tester.pumpAndSettle();
      expect(height(), 600);
    },
  );
  testWidgets('playback interpolates, pauses and follows seeks', (
    tester,
  ) async {
    Future<void> sample(double position, bool playing) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaybackSlider(
            value: position,
            max: 10000,
            playing: playing,
            unitsPerSecond: 1000,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    double value() => tester.widget<Slider>(find.byType(Slider)).value;
    await sample(1000, true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(value(), closeTo(1500, 1));
    await sample(1500, false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(value(), 1500);
    await sample(7000, true);
    expect(value(), 7000);
    await sample(500, true);
    expect(value(), 500);
  });
  testWidgets(
    'counter crossfades from two to three digits without resizing the field',
    (tester) async {
      final c = TextEditingController(text: 'x' * 99);
      addTearDown(c.dispose);
      const field = ValueKey('input');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CountedField(
              controller: c,
              limit: 200,
              child: const SizedBox(key: field, width: 250, height: 60),
            ),
          ),
        ),
      );
      final original = tester.getRect(find.byKey(field));
      c.text += 'x';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('99/200'), findsOneWidget);
      expect(find.text('100/200'), findsOneWidget);
      expect(tester.getRect(find.byKey(field)), original);
      await tester.pumpAndSettle();
      expect(find.text('99/200'), findsNothing);
    },
  );
  for (final theme in [ThemeData.light(), ThemeData.dark()]) {
    testWidgets('notice follows sheet and dialog in ${theme.brightness}', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      final notices = IntrovertNotificationService(navigatorKey: key);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          navigatorKey: key,
          navigatorObservers: [NoticeRoutes.instance],
          home: const Scaffold(body: Text('home')),
        ),
      );
      final context = tester.element(find.text('home'));
      showModalBottomSheet<void>(
        context: context,
        builder: (_) => const SizedBox(height: 200),
      );
      await tester.pumpAndSettle();
      notices.showNotification(message: 'sheet notice');
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('sheet notice')).dy, lessThan(150));
      notices.dismissCurrentNotification();
      await tester.pumpAndSettle();
      key.currentState!.pop();
      await tester.pumpAndSettle();
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(title: Text('panel')),
      );
      await tester.pumpAndSettle();
      notices.showNotification(message: 'dialog notice');
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('dialog notice')).dy, greaterThan(450));
      notices.dismissCurrentNotification();
      await tester.pumpAndSettle();
    });
  }
}
