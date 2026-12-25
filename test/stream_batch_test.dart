import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ConversationProvider chat;
  setUp(() {
    chat = ConversationProvider()
      ..loadMessages([Message(text: '', isUserMessage: false, isThinking: true)])
      ..restoreWaitingState();
  });
  tearDown(() => chat.dispose());

  testWidgets('1000 deltas share one publication after instant first text',
      (tester) async {
    var publications = 0;
    var notifications = 0;
    chat.addListener(() => notifications++);
    chat.messages.last.notifier.addListener(() => publications++);
    chat.appendToLastBotMessage('\nMerhaba');
    expect(chat.messages.last.text, 'Merhaba');
    for (var i = 0; i < 1000; i++) {
      chat.appendToLastBotMessage('ü');
    }
    await tester.pump(const Duration(milliseconds: 15));
    expect(publications, 1);
    expect(notifications, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(publications, 2);
    expect(notifications, 2);
    expect(chat.messages.last.text, 'Merhaba' + 'ü' * 1000);
  });

  testWidgets('metadata, stop, continuation and finish retain the final delta',
      (tester) async {
    chat.appendToLastBotMessage('a');
    chat.appendToLastBotMessage('b');
    chat.updateLastBotMessageSources([{'url': 'https://example.org'}]);
    chat.updateMessageAtIndex(0, chat.messages.last.copyWith(toolSteps: ['calculate']));
    chat.stopGenerating();
    expect(chat.messages.single.text, 'ab');
    expect(chat.messages.single.toolSteps, ['calculate']);
    expect(chat.messages.single.webSearchSources, hasLength(1));
    chat.prepareForContinuation(0);
    chat.appendToLastBotMessage('c');
    chat.finishBotResponse(0);
    await tester.pump(const Duration(milliseconds: 32));
    expect(chat.messages.single.text, 'abc');
    expect(chat.messages.single.isThinking, isFalse);
  });

  testWidgets('replacing the response never inherits a previous batch', (tester) async {
    chat.appendToLastBotMessage('a');
    chat.appendToLastBotMessage('b');
    chat.updateMessageAtIndex(0, chat.messages.last.copyWith(text: 'new'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(chat.messages.single.text, 'new');
    chat.appendToLastBotMessage('c');
    chat.loadMessages([Message(text: 'other', isUserMessage: false)]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(chat.messages.single.text, 'other');
  });
}
