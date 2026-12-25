import 'dart:math';

import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/services/api.dart';
import 'package:cortex/chat/services/chat_failure.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/chat/services/send/prompt_rules.dart';
import 'package:cortex/chat/services/send/retry_policy.dart';
import 'package:cortex/chat/services/send/tool_output.dart';
import 'package:cortex/chat/services/send/variant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog order, local availability and vision constrain variants', () {
    const variants = <dynamic>[
      {'id': 'guard-small'},
      {'id': 'paid', 'tier': 'Premium', 'modalities': {'image': true}},
      {'id': 'standard'},
      {'id': 'local'},
    ];
    String? select({Set<String>? installed, bool visual = false}) =>
        selectVariantId(
          variants,
          offline: installed != null,
          downloaded: (id) => installed!.contains(id),
          visual: visual,
          visionUnavailable: 'vision',
        );
    expect(select(), 'standard');
    expect(select(visual: true), 'paid');
    expect(select(installed: {'guard-small', 'local'}), 'local');
    expect(select(installed: {'guard-small', 'paid'}), 'guard-small');
    expect(select(installed: {}), isNull);
    expect(
      () => select(installed: {'standard'}, visual: true),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'VISION_UNAVAILABLE')),
    );
  });

  test('bounded history matches the old full scan including repeated turns', () {
    final rng = Random(42);
    const samples = ['', ' ', ' x', 'x ', 'x', '🙂', 'Şubat', 'abc\n'];
    final messages = <Message>[];
    for (var i = 0; i < 300; i++) {
      final current = samples[rng.nextInt(samples.length)];
      final old = messages
          .where((m) => m.isUserMessage && m.text.trim().isNotEmpty)
          .map((m) => m.text)
          .toList();
      if (old.isNotEmpty && old.last.trim() == current.trim()) {
        old.removeLast();
      }
      const keep = PromptFirewall.multiTurnWindow - 1;
      expect(recentUserTurnsBefore(messages, current),
          old.length > keep ? old.sublist(old.length - keep) : old);
      messages.add(Message(text: current, isUserMessage: rng.nextBool()));
    }
  });

  test('preserve widget marker, summary and unstructured results', () {
    for (final raw in ['{', '  text ', '{}', '[1]', '{"widget":1}']) {
      expect(parseToolOutput(raw), (contextText: raw, marker: null));
    }
    expect(
      parseToolOutput(' {"widget":"weather","data":{"city":"İzmir"},'
          '"summary":"Güneşli"}'),
      (contextText: 'Güneşli', marker: '<<<WIDGET:weather>>>{"city":"İzmir"}<<<END>>>'),
    );
    expect(parseToolOutput('{"widget":"w","data":3}'),
        (contextText: '', marker: '<<<WIDGET:w>>>null<<<END>>>'));
  });

  test('replay policy protects credits, actions, attachments and manual retries', () {
    bool repeat(Object error, {bool media = false, bool manual = false}) =>
        canRepeatSend(error, hasAttachments: media, isExplicitRetry: manual);
    for (final code in [...chatCreditCodes, 'PLUGIN_ACTION_STARTED', 'USER_CANCELLED',
      'MODERATION_UNAVAILABLE', 'RATE_LIMITED', 'CONNECTION_ERROR', 'IMAGE_EDIT_FAILED']) {
      expect(repeat(ApiException('failure', code: code)), isFalse, reason: code);
    }
    final error = ApiException('server', code: 'EMPTY_RESPONSE');
    expect(repeat(error), isTrue);
    expect(repeat(error, media: true), isFalse);
    expect(repeat(error, manual: true), isFalse);
    expect(shouldFallbackServerErrorToDynamic(error, 'CORTEX/AUTO'), isFalse);
    expect(shouldFallbackServerErrorToDynamic(error, 'dynamic'), isFalse);
    expect(shouldFallbackServerErrorToDynamic(error, 'manual'), isTrue);
    expect(shouldFallbackServerErrorToDynamic(
        ApiException('credits', code: 'insufficient_credits'), 'manual'), isFalse);
  });
}
