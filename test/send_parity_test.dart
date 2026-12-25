import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/services/send.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offline routing stays local independently of title connectivity', () {
    for (final canChoose in [false, true]) {
      for (final online in [false, true]) {
        for (final server in [false, true]) {
          expect(lowCreditsForcesDynamicChat(
            canChooseModel: canChoose, selectedModelIsServerSide: server,
          ), server && !canChoose);
          expect(shouldGenerateTitleRemotely(
            isServerSide: server, hasInternet: online,
          ), server || online);
        }
      }
    }
  });

  testWidgets('split Unicode, Markdown and whitespace survive manual flush and finish',
      (tester) async {
    final chat = ConversationProvider()
      ..loadMessages([Message(text: '', isUserMessage: false, isThinking: true)])
      ..restoreWaitingState();
    addTearDown(chat.dispose);
    chat.appendToLastBotMessage('  ');
    chat.appendToLastBotMessage('\n  Çağrı');
    expect(chat.messages.single.text, 'Çağrı');
    for (final part in [' ', '**', 'ışık', '**', '\n', '👩', '\u200d', '💻']) {
      chat.appendToLastBotMessage(part);
    }
    chat.flushStreamUpdates();
    expect(chat.messages.single.text, 'Çağrı **ışık**\n👩‍💻');
    chat.appendToLastBotMessage('!');
    chat.finishBotResponse(0);
    await tester.pump(const Duration(milliseconds: 32));
    expect(chat.messages.single.text, 'Çağrı **ışık**\n👩‍💻!');
    expect(chat.messages.single.isThinking, isFalse);
  });
}
