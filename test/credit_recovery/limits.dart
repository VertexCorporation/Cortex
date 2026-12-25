part of '../credit_recovery_test.dart';

void _registerLimits() {
  group('CreditsManager briefing dismissals — app-session-wide cooldown',
      () {
    final manager = CreditsManager.instance;

    setUp(manager.debugResetCreditBriefingDismissals);

    test('a dismissal suppresses the same kind for two hours', () {
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isFalse);
      manager.dismissCreditBriefing('freeDeclining');
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isTrue);
      // One hour in: still inside the window.
      manager.debugAgeCreditBriefingDismissals(const Duration(hours: 1));
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isTrue);
      // Past two hours: eligible again on the next ordinary evaluation.
      manager.debugAgeCreditBriefingDismissals(
          const Duration(hours: 1, minutes: 1));
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isFalse);
    });

    test("a different kind never inherits another kind's dismissal", () {
      manager.dismissCreditBriefing('freeDeclining');
      expect(manager.isCreditBriefingSuppressed('exhausted'), isFalse);
    });

    test('only a genuinely healthy observed balance clears the records', () {
      manager.dismissCreditBriefing('exhausted');
      // Snapshot gap (unknown balance): must never look like recovery.
      manager.observeCreditBriefingState(
          credits: null, debtFloor: _debtFloor);
      expect(manager.isCreditBriefingSuppressed('exhausted'), isTrue);
      // Declining band: a warning briefing would still resolve.
      manager.observeCreditBriefingState(credits: 0, debtFloor: _debtFloor);
      expect(manager.isCreditBriefingSuppressed('exhausted'), isTrue);
      // At the debt floor: the exhausted briefing itself would resolve.
      manager.observeCreditBriefingState(
          credits: _debtFloor, debtFloor: _debtFloor);
      expect(manager.isCreditBriefingSuppressed('exhausted'), isTrue);
      // Known healthy balance: every warning band is left behind.
      manager.observeCreditBriefingState(credits: 25, debtFloor: _debtFloor);
      expect(manager.isCreditBriefingSuppressed('exhausted'), isFalse);
    });

    test('dispose ends the session: the next one starts with no records',
        () {
      manager.dismissCreditBriefing('freeDeclining');
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isTrue);
      manager.dispose();
      expect(manager.isCreditBriefingSuppressed('freeDeclining'), isFalse);
    });
  });

  group('CreditLimits.operationCosts — server-published pricing', () {
    test('parses the operationCosts map from a creditLimits document', () {
      // The fixture mirrors the live server table (DEFAULT_CREDIT_CHARGES in
      // Fulcrum's subscription.js) so a server price change that forgets the
      // published contract shows up here as a stale mirror.
      final limits = CreditLimits.fromData({
        'dailyGrant': 100,
        'debtFloor': -100,
        'operationCosts': {
          'easy': 1,
          'medium': 5,
          'hard': 10,
          'image': 25,
          'speech': 25,
          'document': 25,
          'video': 500,
          'music': 500,
        },
      });
      expect(limits.dailyGrant, 100);
      expect(limits.debtFloor, -100);
      expect(limits.operationCosts['easy'], 1);
      expect(limits.operationCosts['medium'], 5);
      expect(limits.operationCosts['hard'], 10);
      expect(limits.operationCosts['image'], 25);
      expect(limits.operationCosts['speech'], 25);
      expect(limits.operationCosts['document'], 25);
      expect(limits.operationCosts['video'], 500);
      expect(limits.operationCosts['music'], 500);
    });

    test('missing or malformed operationCosts resolve to an empty map', () {
      expect(
        CreditLimits.fromData({'dailyGrant': 100, 'debtFloor': -100})
            .operationCosts,
        isEmpty,
      );
      expect(CreditLimits.fromData(null).operationCosts, isEmpty);
      // An explicit null publication is as good as an absent one.
      expect(
        CreditLimits.fromData({
          'dailyGrant': 100,
          'debtFloor': -100,
          'operationCosts': null,
        }).operationCosts,
        isEmpty,
      );
      expect(CreditLimits.fallback.operationCosts, isEmpty);
      // Non-integer costs are dropped rather than crashing the parse.
      expect(
        CreditLimits.fromData({
          'dailyGrant': 100,
          'debtFloor': -100,
          'operationCosts': {'image': 'lots'},
        }).operationCosts,
        isEmpty,
      );
    });

    test('null and fractional entries cannot resurface the Map<String,int> '
        'subtype crash', () {
      // Regression pin for the historic
      // "type 'Null' is not a subtype of type 'Map<String, int>'" crash:
      // every entry passes the `is Map` / `is int` narrowing before it may
      // enter the typed slot, so a hostile snapshot degrades to a partial
      // map instead of throwing.
      final limits = CreditLimits.fromData({
        'dailyGrant': 100,
        'debtFloor': -100,
        'operationCosts': {
          'image': null, // null value inside the map → dropped
          'video': 500.7, // fractional num → truncated to int
          'music': true, // non-numeric → dropped
          'speech': 25,
        },
      });
      expect(limits.operationCosts, {'video': 500, 'speech': 25});
    });
  });

  group('CreditsManager.canGenerate — per-operation affordability gate', () {
    final manager = CreditsManager.instance;
    const costs = {'image': 100, 'video': 1000, 'speech': 100};

    setUp(() {
      manager.debugSetCreditLimits(const CreditLimits(
        dailyGrant: 100,
        debtFloor: -100,
        operationCosts: costs,
      ));
      manager.spendableNotifier.value = null;
      manager.accessNotifier.value = CreditAccess.full;
    });

    test('published cost is read per lane (audio → speech lane)', () {
      expect(manager.defaultCostFor('image'), 100);
      expect(manager.defaultCostFor('video'), 1000);
      expect(manager.defaultCostFor('speech'), 100);
      expect(manager.defaultCostFor('unknown'), isNull);
    });

    test('fail-open without a balance snapshot (server stays the gate)', () {
      manager.spendableNotifier.value = null;
      expect(manager.canGenerate('video'), isTrue);
    });

    test('face-value affordability: the balance must cover the cost', () {
      manager.spendableNotifier.value = 150;
      // 150 >= 100: comfortably affordable.
      expect(manager.canGenerate('image'), isTrue);
      // 150 < 1000: the server would accept the charge (the balance stays
      // above the -100 floor), but the UI must not arm a request the user
      // cannot pay for at face value — the action is presented as
      // disabled / routes to Funds instead.
      expect(manager.canGenerate('video'), isFalse);
    });

    test('a balance below the published cost is refused even above the floor',
        () {
      // The user's scenario: 20 credits against a lane that costs more
      // (e.g. 25). The old debt-floor arithmetic (20 - 25 = -5 >= -50)
      // armed the request and let the balance dip negative; the new
      // contract requires the full face value up front.
      manager.spendableNotifier.value = 20;
      expect(manager.canGenerate('image'), isFalse);
      // Exactly enough is affordable (inclusive boundary).
      manager.spendableNotifier.value = 100;
      expect(manager.canGenerate('image'), isTrue);
    });

    test('negative balances never arm a media lane (full band required)', () {
      // Above the floor, so the old blocked-only check passed and the
      // charge arithmetic could still succeed — but evaluateCreditPolicy
      // refuses media for ANY negative balance (media_blocked), so the
      // client must present the lane as unavailable.
      manager.spendableNotifier.value = -10;
      expect(manager.canGenerate('image'), isFalse);
      expect(manager.canGenerate('video'), isFalse);
      expect(manager.canGenerate('speech'), isFalse);
    });

    test('blocked band refuses regardless of the balance', () {
      manager.spendableNotifier.value = 5000;
      manager.accessNotifier.value = CreditAccess.blocked;
      expect(manager.canGenerate('image'), isFalse);
    });

    test('low_only band refuses media even with a comfortable balance', () {
      manager.spendableNotifier.value = 5000;
      manager.accessNotifier.value = CreditAccess.lowOnly;
      expect(manager.canGenerate('image'), isFalse);
    });

    test('unknown lane fails open (server still enforces the real cost)', () {
      manager.spendableNotifier.value = 5;
      // 'music' is absent from the published snapshot in this group.
      expect(manager.canGenerate('music'), isTrue);
    });
  });

  group('ConversationProvider credit recovery — one natural assistant message',
      () {
    test('inserts exactly one plain assistant reply with the user turn', () {
      final provider = ConversationProvider();
      final index = provider.showCreditRecovery(
        Message(text: 'draw me a cat', isUserMessage: true),
        'You have run out of credits today.',
      );
      expect(index, isNotNull);
      expect(provider.messages.length, 2);
      expect(provider.messages.first.isUserMessage, isTrue);
      expect(provider.messages[index!].isUserMessage, isFalse);
      expect(provider.messages[index].isError, isFalse);
      expect(provider.messages[index].isThinking, isFalse);
      // A recovery reply is a real conversational turn: it stays in context
      // and is not styled as an error.
      expect(provider.messages[index].includeInContext, isTrue);
      expect(
          provider.messages[index].text, 'You have run out of credits today.');
    });

    test('converts an in-flight thinking bubble instead of duplicating', () {
      final provider = ConversationProvider();
      provider.appendBackgroundRestoredMessage(
          Message(text: '', isUserMessage: false, isThinking: true));
      final index = provider.showCreditRecovery(
        Message(text: 'hi', isUserMessage: true),
        'out of credits',
      );
      // The thinking bubble became the recovery reply; no duplicate pair.
      expect(provider.messages.length, 1);
      expect(provider.messages[index!].isThinking, isFalse);
      expect(provider.messages[index].isError, isFalse);
      expect(provider.messages[index].text, 'out of credits');
    });

    test('refinement replaces the text; stale refinements are dropped', () {
      final provider = ConversationProvider();
      final index = provider.showCreditRecovery(
        Message(text: 'hi', isUserMessage: true),
        'deterministic copy',
      )!;
      provider.updateCreditRecoveryText(index, 'natural reply');
      expect(provider.messages[index].text, 'natural reply');

      // Out-of-range, unchanged and cross-conversation refinements are all
      // dropped silently — a late reply after a conversation switch must
      // never corrupt the active chat.
      provider.updateCreditRecoveryText(index + 5, 'x');
      provider.updateCreditRecoveryText(index, 'natural reply');
      provider.updateCreditRecoveryText(
        index,
        'other conversation',
        expectedConversationId: 'conv-1',
      );
      expect(provider.messages[index].text, 'natural reply');
      expect(provider.messages.length, 2);
    });

    test('unrelated errors remain error bubbles', () {
      final provider = ConversationProvider();
      provider.showSendError(
        Message(text: 'hi', isUserMessage: true),
        'generic failure',
        false,
      );
      expect(provider.messages.length, 2);
      expect(provider.messages.last.isError, isTrue);
      expect(provider.messages.last.includeInContext, isFalse);
      expect(provider.messages.last.text, 'generic failure');
    });
  });

  group('CreditsManager.canSendText - the debt floor closes text input '
      '(mirrors evaluateCreditPolicy State B/C)', () {
    final manager = CreditsManager.instance;

    tearDown(() {
      manager.spendableNotifier.value = null;
      manager.debugSetCreditLimits(CreditLimits.fallback);
    });

    test('text input stays open anywhere above the floor, even deep in debt', () {
      manager.debugSetCreditLimits(
          const CreditLimits(dailyGrant: 50, debtFloor: -50));
      manager.spendableNotifier.value = -49;
      expect(manager.canSendText, isTrue);
      manager.spendableNotifier.value = -1;
      expect(manager.canSendText, isTrue);
    });

    test('exactly at the floor text input becomes unavailable', () {
      manager.debugSetCreditLimits(
          const CreditLimits(dailyGrant: 50, debtFloor: -50));
      manager.spendableNotifier.value = -50;
      expect(manager.canSendText, isFalse);
      // One credit above the floor reopens it:
      manager.spendableNotifier.value = -49;
      expect(manager.canSendText, isTrue);
    });
  });
}
