import 'dart:ui' show AppLifecycleState;
import 'dart:async';
import 'dart:convert';

import 'package:cortex/system/actions.dart';
import 'package:cortex/system/replies.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('selection, image and empty assistant actions are drafts only', () {
    final draft = ComposeAction.fromPlatform({
      'text': 'Selected text',
      'image': '/cache/a.jpg',
      'conversation_id': 'wrong',
      'send': true,
    });
    expect(draft, isA<ComposeAction>());
    expect(draft?.image, '/cache/a.jpg');
    expect(draft?.text, 'Selected text');
    expect(ComposeAction.fromPlatform({'text': ''})?.text, '');
    expect(ComposeAction.fromPlatform({'text': 1}), isNull);
    expect(ComposeAction.fromPlatform({'text': '', 'image': false}), isNull);
    expect(ComposeAction.fromPlatform(null), isNull);
  });

  test(
    'reply requires the stored account, conversation and a nonempty answer',
    () async {
      final payload = {
        'type': 'background_chat',
        'conversation_id': 'A',
        'ticket': await ChatReplies.issue('owner', 'A'),
      };
      expect(await ChatReplies.redeem(payload, 'answer', 'other'), isNull);
      expect(await ChatReplies.redeem(payload, 'answer', null), isNull);
      expect(await ChatReplies.redeem(payload, '  ', 'owner'), isNull);
      for (final patch in [
        {'conversation_id': 'B'},
        {'ticket': 'fake'},
        {'type': 'news'},
      ]) {
        expect(
          await ChatReplies.redeem({...payload, ...patch}, 'answer', 'owner'),
          isNull,
        );
      }
      final results = await Future.wait([
        ChatReplies.redeem(payload, ' answer ', 'owner'),
        ChatReplies.redeem(payload, ' answer ', 'owner'),
      ]);
      final reply = results.whereType<ReplyAction>().single;
      expect(reply.text, 'answer');
      expect(reply.conversationId, 'A');
      expect(reply.owner, 'owner');
      expect(await ChatReplies.redeem(payload, 'replay', 'owner'), isNull);
    },
  );

  test('stale notifications cannot send messages', () async {
    SharedPreferences.setMockInitialValues({
      'chat.reply.tickets': jsonEncode({
        'expired': {'created': 0, 'owner': 'owner', 'chat': 'A'},
      }),
    });
    expect(
      await ChatReplies.redeem(
        {
          'type': 'background_chat',
          'conversation_id': 'A',
          'ticket': 'expired',
        },
        'text',
        'owner',
      ),
      isNull,
    );
  });

  testWidgets(
    'bootstrap, resume and delivery during a pending import are serialized',
    (tester) async {
      const channel = MethodChannel('com.vertex.cortex/actions');
      final messenger = tester.binding.defaultBinaryMessenger;
      final queue = ChatActions();
      final items = ['share', 'screen'];
      messenger.setMockMethodCallHandler(channel, (call) async {
        expectSync(call.method, 'take');
        return items.isEmpty ? null : {'text': items.removeAt(0)};
      });
      final received = <String>[];
      final first = Completer<void>();
      Future<void> handle(ChatAction action) async {
        received.add(action.text);
        if (received.length == 1) await first.future;
      }

      queue.enqueue(const ReplyAction('cold', 'A', 'owner'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      queue.attach(handle);
      await tester.pump();
      queue.enqueue(const ReplyAction('warm', 'B', 'owner'));
      expect(received, ['cold']);
      first.complete();
      await tester.pump();
      expect(received, ['cold', 'warm', 'share', 'screen']);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      items.add('new');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(received.last, 'new');
      queue.detach(handle);
      messenger.setMockMethodCallHandler(channel, null);
    },
  );
}
