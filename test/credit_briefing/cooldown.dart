part of '../credit_briefing_test.dart';

void _registerCooldown() {
  group('credit dismissal cooldown (app-session-wide, two hours)', () {
    testWidgets(
        'the same kind stays hidden within the two hours across rebuilds, chat '
        'switches and countdown ticks', (tester) async {
      await tester.pumpWidget(
          _app(credits: 0, renewalAt: _renewalIn(hours: 5, minutes: 42)));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final msg = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(msg), findsOneWidget);

      await tester.tap(_txt(msg));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // An input focus or ordinary rebuild re-runs the evaluation, never
      // the cooldown.
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // Opening another chat evaluates again: still within the window.
      await tester.pumpWidget(_app(credits: 0, conversationId: 'other'));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // A countdown tick is not a state change either.
      await tester.pumpWidget(
          _app(credits: 0, renewalAt: _renewalIn(hours: 3, minutes: 5)));
      await tester.pumpAndSettle();
      expect(_txt(loc.creditWarningFreeDecliningMessage('3 hours 5 minutes')),
          findsNothing);
      await _tearDown(tester);
    });

    testWidgets('the cooldown is owned by the app session, not the widget',
        (tester) async {
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final msg = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(msg), findsOneWidget);

      await tester.tap(_txt(msg));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // The overlay's State is recreated whenever a chat screen remounts:
      // a per-widget dismissal would reset here and re-show the briefing.
      await tester.pumpWidget(Container());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
          _app(credits: 0, conversationId: 'freshly-opened-chat'));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);
      await _tearDown(tester);
    });

    testWidgets(
        'a transient missing balance never resurrects a dismissed briefing',
        (tester) async {
      await tester.pumpWidget(_app(credits: 0, conversationId: 'chat-a'));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final msg = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(msg), findsOneWidget);

      await tester.tap(_txt(msg));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // Opening another chat can evaluate through a momentary snapshot gap
      // (the balance is still unknown, so no briefing resolves). Resolving
      // no briefing must not be mistaken for recovery — that is exactly
      // what wiped the dismissal mid-session when the overlay owned the
      // records.
      await tester.pumpWidget(_app(credits: null, conversationId: 'chat-b'));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // The snapshot lands back in the same band: still inside the window.
      await tester.pumpWidget(_app(credits: 0, conversationId: 'chat-b'));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);
      await _tearDown(tester);
    });

    testWidgets(
        'the same kind may reappear after the two-hour window, via the normal '
        'trigger flow', (tester) async {
      await tester.pumpWidget(
          _app(credits: 0, renewalAt: _renewalIn(hours: 5, minutes: 42)));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final msg = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(msg), findsOneWidget);

      await tester.tap(_txt(msg));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // Two hours and a minute pass with the user doing nothing else: the
      // panel must not pop back open on its own once it becomes eligible.
      CreditsManager.instance.debugAgeCreditBriefingDismissals(
          const Duration(hours: 2, minutes: 1));
      await tester.pump(const Duration(hours: 2, minutes: 1));
      expect(_txt(msg), findsNothing);

      // The next ordinary evaluation (input focus, rebuild…) shows it again.
      await tester.pumpWidget(
          _app(credits: 0, renewalAt: _renewalIn(hours: 4, minutes: 41)));
      await tester.pumpAndSettle();
      expect(_txt(loc.creditWarningFreeDecliningMessage('4 hours 41 minutes')),
          findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets('a different kind appears immediately during the cooldown',
        (tester) async {
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final declining = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(declining), findsOneWidget);

      await tester.tap(_txt(declining));
      await tester.pumpAndSettle();
      expect(_txt(declining), findsNothing);

      // Reaching the debt floor is a different logical kind: it shows even
      // seconds after the previous dismissal.
      await tester.pumpWidget(_app(credits: -50));
      await tester.pumpAndSettle();
      expect(_txt(loc.creditWarningExhaustedMessage('5 hours 42 minutes')), findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets('a healthy recovery followed by a later dip warns afresh',
        (tester) async {
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final declining = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(declining), findsOneWidget);

      await tester.tap(_txt(declining));
      await tester.pumpAndSettle();
      expect(_txt(declining), findsNothing);

      // Back to a healthy balance: the recovery clears the cooldown, so
      // re-entering the band is a fresh state transition, well within the
      // two-hour window.
      await tester.pumpWidget(_app(credits: 25));
      await tester.pumpAndSettle();
      expect(_txt(declining), findsNothing);

      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      expect(_txt(declining), findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets(
        'a swipe dismissal starts the same cooldown and expires with it',
        (tester) async {
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      final msg = loc.creditWarningFreeDecliningMessage('5 hours 42 minutes');
      expect(_txt(msg), findsOneWidget);

      await tester.fling(_txt(msg), const Offset(0, 300), 2000.0);
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // Within the two-hour window the swipe keeps it hidden, exactly like
      // a tap.
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsNothing);

      // Past the two-hour window it is eligible again, on the next rebuild.
      CreditsManager.instance.debugAgeCreditBriefingDismissals(
          const Duration(hours: 2, minutes: 1));
      await tester.pumpWidget(_app(credits: 0));
      await tester.pumpAndSettle();
      expect(_txt(msg), findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets(
        'non-credit dismissals keep their hide-until-state-changes behavior',
        (tester) async {
      Widget videoApp() =>
          _app(credits: 100, isDynamicChat: false, isVideoModel: true);

      await tester.pumpWidget(videoApp());
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(_txt(loc.videoPremiumWarning), findsOneWidget);

      await tester.tap(_txt(loc.videoPremiumWarning));
      await tester.pumpAndSettle();
      expect(_txt(loc.videoPremiumWarning), findsNothing);

      // Rebuilds keep it dismissed…
      await tester.pumpWidget(videoApp());
      await tester.pumpAndSettle();
      expect(_txt(loc.videoPremiumWarning), findsNothing);

      // …and it never adopted the credit cooldown: even past the two-hour
      // window it stays hidden until its underlying condition changes.
      CreditsManager.instance.debugAgeCreditBriefingDismissals(
          const Duration(hours: 2, minutes: 1));
      await tester.pumpWidget(videoApp());
      await tester.pumpAndSettle();
      expect(_txt(loc.videoPremiumWarning), findsNothing);

      // Leaving the video model resolves no briefing, as before.
      await tester.pumpWidget(
          _app(credits: 100, isDynamicChat: false, isVideoModel: false));
      await tester.pumpAndSettle();
      expect(_txt(loc.videoPremiumWarning), findsNothing);
      await _tearDown(tester);
    });
  });

  group('non-credit briefings', () {
    testWidgets('positive credits show no briefing', (tester) async {
      await tester.pumpWidget(_app(credits: 30));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(_txt(loc.reachedLimit), findsNothing);
      expect(
          _txt(loc.creditWarningFreeDecliningMessage('5 hours 42 minutes')), findsNothing);
      expect(_txt(loc.creditWarningExhaustedMessage('5 hours 42 minutes')), findsNothing);
      await _tearDown(tester);
    });

    testWidgets('manual models get the same credit bands', (tester) async {
      await tester.pumpWidget(_app(credits: 0, isDynamicChat: false));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(_txt(loc.creditWarningFreeDecliningMessage('5 hours 42 minutes')),
          findsOneWidget);

      await tester.pumpWidget(_app(credits: -50, isDynamicChat: false));
      await tester.pumpAndSettle();
      expect(
          _txt(loc.creditWarningExhaustedMessage('5 hours 42 minutes')), findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets('video premium warning shows while credits last',
        (tester) async {
      await tester.pumpWidget(
          _app(credits: 100, isDynamicChat: false, isVideoModel: true));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(_txt(loc.videoPremiumWarning), findsOneWidget);
      await _tearDown(tester);
    });

    testWidgets('exhaustion preempts the video premium warning',
        (tester) async {
      await tester.pumpWidget(
          _app(credits: -50, isDynamicChat: false, isVideoModel: true));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(
          _txt(loc.creditWarningExhaustedMessage('5 hours 42 minutes')), findsOneWidget);
      expect(_txt(loc.videoPremiumWarning), findsNothing);
      await _tearDown(tester);
    });

    testWidgets('nothing renders before the user state is ready',
        (tester) async {
      await tester.pumpWidget(_app(credits: -50, isUserStateReady: false));
      await tester.pumpAndSettle();
      final loc = _loc(tester);
      expect(_txt(loc.creditWarningExhaustedMessage('5 hours 42 minutes')), findsNothing);
      await _tearDown(tester);
    });
  });
}
