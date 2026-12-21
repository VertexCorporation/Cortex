import 'package:cortex/chat/screen/widgets/call_invitation.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:cortex/notifications/call_policy.dart';
import 'package:cortex/notifications/preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final start = DateTime(2026, 12, 1, 10);
  final next = DateTime(2026, 12, 2, 10);
  late CallPolicy calls;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    calls = CallPolicy(await SharedPreferences.getInstance(), 'alice');
  });
  test('off by default and opt-in isolated by account', () async {
    expect(calls.enabled, isFalse);
    expect(await calls.reserve(next), isFalse);
    await calls.configure(true, start);
    expect(CallPolicy(calls.prefs, 'bob').enabled, isFalse);
    expect(calls.due(start), isFalse);
    expect(calls.due(next), isTrue);
  });
  test('daytime bounds and quiet hours', () async {
    await calls.configure(true, start);
    expect(calls.due(DateTime(2026, 12, 3, 9, 59)), isFalse);
    expect(calls.due(DateTime(2026, 12, 3, 19, 59)), isTrue);
    expect(calls.due(DateTime(2026, 12, 3, 20)), isFalse);
    expect(
      NoticePolicy({'quiet': true, 'start': 1200, 'end': 660}).permits(next),
      isFalse,
    );
    expect(NoticePolicy({'push': false}).permits(next), isFalse);
  });
  test(
    'simultaneous attempts reserve only once and persist for seven days',
    () async {
      await calls.configure(true, start);
      expect(await Future.wait([calls.reserve(next), calls.reserve(next)]), [
        true,
        false,
      ]);
      final restored = CallPolicy(calls.prefs, 'alice');
      expect(restored.due(next.add(const Duration(days: 6))), isFalse);
      expect(restored.due(next.add(const Duration(days: 7))), isTrue);
    },
  );
  test('switching off and on cannot bypass cooldown', () async {
    await calls.configure(true, start);
    await calls.reserve(next);
    await calls.configure(false, next);
    expect(calls.due(next.add(const Duration(days: 14))), isFalse);
    await calls.configure(true, next);
    expect(calls.due(next.add(const Duration(days: 2))), isFalse);
  });

  for (final (label, result) in [('Yanıtla', true), ('Reddet', false)]) {
    testWidgets('Incoming call returns the explicit choice: $label', (
      tester,
    ) async {
      bool? answer;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  answer = await showDialog<bool>(
                    context: context,
                    builder: (_) => const IncomingCallScreen(),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Gelen sesli arama'), findsOneWidget);
      expect(answer, isNull);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(answer, result);
      expect(find.byType(IncomingCallScreen), findsNothing);
    });
  }
}
