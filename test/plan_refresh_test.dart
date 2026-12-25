import 'dart:convert';
import 'dart:io';

import 'package:cortex/brand/refresh.dart';
import 'package:cortex/funds/plan_copy.dart';
import 'package:cortex/server/subscription.dart';
import 'package:cortex/tasks/limits.dart';
import 'package:cortex/tasks/task.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only open tasks occupy slots, including after downgrade', () {
    for (final tier in SubscriptionTier.values) {
      final n = [5, 10, 15, 20][tier.index];
      final tasks = List.generate(n, (i) => CortexTask(id: '$i', title: 'T'));
      expect(canActivateTask(tasks, tier), isFalse);
      tasks[0] = tasks[0].copyWith(isDone: true);
      expect(canActivateTask(tasks, tier), isTrue);
      tasks.addAll(List.of(tasks));
      expect(canActivateTask(tasks, tier), isFalse);
    }
  });

  test('reject invalid or missing copy without mixing languages', () {
    for (final data in ['', '{', '[]', '{"tr":{"pro":["@bogus"]}}',
        '{"tr":{"pro":[""]}}', '{"de":{"pro":["Hallo"]}}']) {
      expect(PlanCopy.resolve(data, 'tr', 'pro', ['yerel'], {}), ['yerel']);
    }
    expect(PlanCopy.resolve('{"tr":{"pro":["@plugins","10"]}}', 'tr',
        'pro', ['eski'], {'@plugins':'Eklenti'}), ['Eklenti','10']);
  });

  test('all template locales and plan rows resolve', () {
    final raw = File('docs/cortex_plan_benefits_v1.json').readAsStringSync();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    expect(map.length, 20);
    for (final code in map.keys) {
      for (final tier in SubscriptionTier.values.skip(1)) {
        final items = PlanCopy.resolve(raw, code, tier.value, [], {
          for (final id in ['@plugins','@models','@voice','@attachments','@video']) id:id,
        });
        expect(items.length, greaterThanOrEqualTo(6));
        expect(items[1], contains(activeTaskLimit(tier).toString()));
      }
    }
  });

  testWidgets('refresh glyph blinks, turns, settles and respects reduced motion', (tester) async {
    Future<void> draw(bool busy, bool reduced) => tester.pumpWidget(
      MediaQuery(data: MediaQueryData(disableAnimations: reduced),
        child: CortexRefreshGlyph(busy: busy)));
    for (final reduced in [false, true]) {
      await draw(false, reduced);
      await draw(true, reduced);
      await tester.pump(const Duration(milliseconds: 440));
      final opacity = tester.widget<Opacity>(find.byType(Opacity)).opacity;
      expect(opacity, reduced ? equals(1.0) : lessThan(1.0));
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, closeTo(1, .001));
    }
  });
}
