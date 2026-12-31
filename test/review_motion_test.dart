import 'package:cortex/notifications/introvert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('review crosses composer, fades and leaves chat geometry intact', (tester) async {
    final progress = AnimationController(vsync: tester);
    addTearDown(progress.dispose);
    const chat = Key('chat');
    const panel = Key('panel');
    const field = Key('field');
    await tester.pumpWidget(MaterialApp(home: Stack(children: [
      const Positioned.fill(child: SizedBox(key: chat)),
      const Positioned(bottom: 0, child: SizedBox(key: field, height: 56, width: 300)),
      Positioned(bottom: 66, child: ReviewNoticeMotion(
        progress: progress, composerHeight: 56,
        child: const SizedBox(key: panel, width: 300, height: 80),
      )),
    ])));
    Rect rect(Key k) => tester.getRect(find.byKey(k));
    final before = rect(chat);
    final input = rect(field);
    double alpha() => tester.widget<Opacity>(find.descendant(
        of: find.byType(ReviewNoticeMotion), matching: find.byType(Opacity))).opacity;
    expect(rect(panel).top, closeTo(input.bottom + 2, .01));
    expect(alpha(), 0);
    progress.value = .5;
    await tester.pump();
    final mid = rect(panel).top;
    expect(alpha(), closeTo(.5, .01));
    progress.value = 1;
    await tester.pump();
    expect(rect(panel).bottom, input.top - 10);
    expect(rect(panel).top, lessThan(mid));
    expect(alpha(), 1);
    progress.value = .5;
    await tester.pump();
    expect(rect(panel).top, mid);
    progress.value = 0;
    await tester.pump();
    expect(alpha(), 0);
    expect(rect(panel).top, greaterThan(input.bottom));
    expect(rect(chat), before);
    expect(rect(field), input);
  });
}
