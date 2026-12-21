import 'dart:async';

import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/services/chat_failure.dart';
import 'package:cortex/chat/services/context.dart';
import 'package:cortex/chat/services/regenerate.dart';
import 'package:cortex/chat/services/scroll.dart';
import 'package:cortex/chat/services/send.dart';
import 'package:cortex/chat/services/stop.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Models extends Fake implements ModelService {}

class _Stop extends Fake implements StopService {}

class _Send extends Fake implements SendService {
  final calls = <Map<Symbol, dynamic>>[];
  final completion = Completer<bool>();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #sendMessage) {
      calls.add(invocation.namedArguments);
      return completion.future;
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  final user = Message(
    text: 'Merge these pictures',
    isUserMessage: true,
    attachmentPaths: const ['first.jpg', 'second.jpg'],
    inputMode: 'imageGeneration',
    model: 'cortex/auto',
  );
  final error = Message(
    text: 'Couldn’t edit the image.',
    isUserMessage: false,
    isError: true,
    errorCode: 'IMAGE_EDIT_FAILED',
    includeInContext: false,
  );
  final followup = Message.user(text: 'Hello');

  test('failed photos stay out of later text requests after reopening', () {
    final history = [
      user,
      error,
      followup,
    ].map((m) => Message.fromMap(m.toMap())).toList();
    expect(history.first.attachmentPaths, user.attachmentPaths);
    expect(history.first.inputMode, 'imageGeneration');
    expect(history[1].errorCode, 'IMAGE_EDIT_FAILED');
    expect(ContextService.historyForRequest(history), [history.last]);
    expect(ContextService.historyForRequest([user, error, user]), [user]);
    expect(canRetryChatFailure('CREDIT_POLICY_BLOCKED'), isFalse);
    expect(canRetryChatFailure('CONTENT_FLAGGED'), isFalse);
    expect(canRetryChatFailure('ATTACHMENT_TOO_LARGE'), isFalse);
    expect(canRetryChatFailure('IMAGE_EDIT_FAILED'), isTrue);
  });

  test(
    'history excludes the manually added turn but keeps it on continue',
    () async {
      final chat = ConversationProvider()
        ..loadMessages([
          user,
          error,
          followup,
          Message(text: '', isThinking: true, isUserMessage: false),
        ]);
      addTearDown(chat.dispose);
      final service = ContextService(
        conversationProvider: chat,
        modelService: _Models(),
      );
      Future<List<Map<String, dynamic>>> history(bool include) =>
          service.buildContextMessages(
            includeLastUser: include,
            includePastConversationRecall: false,
            targetModelId: 'cortex/auto',
            langCode: 'en',
          );
      expect(await history(false), isEmpty);
      expect(await history(true), [
        {'role': 'user', 'content': 'Hello'},
      ]);
    },
  );

  for (final older in [true, false]) {
    testWidgets('retry keeps attachments and later turns (older=$older)', (
      tester,
    ) async {
      final chat = ConversationProvider()
        ..setConversationContext('chat', 'Chat')
        ..loadMessages([user, error, if (older) followup]);
      addTearDown(chat.dispose);
      final send = _Send();
      final service = RegenerateService(
        conversationProvider: chat,
        stopService: _Stop(),
        sendService: send,
        scrollService: ScrollService(),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SizedBox(key: Key('chat')),
          pageRouteBuilder: _route,
        ),
      );
      final context = tester.element(find.byKey(const Key('chat')));
      final first = service.onRegenerate(1, context: context);
      final second = service.onRegenerate(1, context: context);
      if (older) {
        await Future.wait([first, second]);
        expect(send.calls, isEmpty);
        expect(chat.messages, [user, error, followup]);
        return;
      }
      expect(send.calls, hasLength(1));
      final args = send.calls.single;
      expect(args[#retryUserMessage], same(user));
      expect(args[#messageText], user.text);
      expect(args[#overrideModelId], user.model);
      expect(args[#isRegenerate], !older);
      if (older) {
        expect(chat.messages, [user, error, followup]);
      } else {
        expect(chat.messages, hasLength(2));
        expect(chat.messages.last.isThinking, isTrue);
      }
      send.completion.complete(true);
      await Future.wait([first, second]);
    });
  }
}

PageRoute<T> _route<T>(RouteSettings settings, WidgetBuilder builder) =>
    PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    );
