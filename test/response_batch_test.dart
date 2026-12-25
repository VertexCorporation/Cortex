import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('metadata and text share the same timer, even with reentry',
      (tester) async {
    final chat = ConversationProvider();
    addTearDown(chat.dispose);
    chat.appendToLastBotMessage('\nA');
    var notifications = 0;
    chat.addListener(() {
      notifications++;
      if (notifications == 1) chat.appendToLastBotMessage('C');
    });
    chat.appendToLastBotMessage('B');
    chat.updateLastBotMessageSources([
      {'url': 'https://example.org'},
      {'link': 'https://example.org'},
    ]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(notifications, 1);
    expect(chat.messages.single.webSearchSources, hasLength(1));
    expect(chat.messages.single.text, 'AB');
    await tester.pump(const Duration(milliseconds: 16));
    expect(notifications, 2);
    expect(chat.messages.single.text, 'ABC');
    chat.flushStreamUpdates();
    expect(notifications, 2);
  });

  testWidgets('a cleared conversation cancels pending text and notifications',
      (tester) async {
    for (final logout in [false, true]) {
      final chat = ConversationProvider();
      addTearDown(chat.dispose);
      chat.appendToLastBotMessage('first');
      chat.appendToLastBotMessage('private tail');
      if (logout) {
        chat.resetForLogout();
      } else {
        chat.clearConversation();
      }
      chat.loadMessages([Message(text: 'second', isUserMessage: false)]);
      var notifications = 0;
      chat.addListener(() => notifications++);
      await tester.pump(const Duration(milliseconds: 32));
      expect(chat.messages.single.text, 'second');
      expect(notifications, 0);
    }
  });
}
