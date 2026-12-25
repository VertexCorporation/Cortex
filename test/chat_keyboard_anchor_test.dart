import 'package:cortex/chat/services/keyboard_scroll.dart';
import 'package:cortex/design.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/screen.dart' show MainScreenView;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only chat uses top notices and each catalog owns its search anchor', () {
    expect(MainScreenView.values.where((v) => v.noticesFromTop), [
      MainScreenView.chat,
    ]);
    expect(MainScreenView.space.noticeAnchor, IntrovertNotificationService.spaceSearch);
    expect(MainScreenView.plugins.noticeAnchor, IntrovertNotificationService.pluginsSearch);
  });

  for (final gap in [0.0, 2.0, 180.0]) {
    testWidgets('keyboard opens with a gap of $gap from the last message',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(MaterialApp(
        home: KeyboardInset(
          smoothJumps: true,
          child: ListView.builder(
            physics: ChatKeyboardPhysics(tester.view),
            controller: controller,
            itemCount: 100,
            itemExtent: 48,
            itemBuilder: (_, i) => Text('Message $i'),
          ),
        ),
      ));
      final start = controller.position.maxScrollExtent - gap;
      controller.jumpTo(start);
      await tester.pump();
      for (final height in [48.0, 110.0, 200.0, 300.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: height);
        await tester.pump();
        expect(controller.offset, closeTo(gap == 0 ? start + height : start, .01));
      }
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(start, .01));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(controller.offset, closeTo(
        gap == 0 ? controller.position.maxScrollExtent : start, .01,
      ));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(gap == 0 ? start + 300 : start, .01));
    });
  }
}
