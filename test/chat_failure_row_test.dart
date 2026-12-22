import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/messages/tiles/ai.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('retry keeps both attachments and replaces only the final failure',
      (tester) async {
    final chat = ConversationProvider();
    addTearDown(chat.dispose);
    final user = Message(
      text: 'edit',
      isUserMessage: true,
      attachmentPaths: ['a.png', 'b.png'],
    );
    chat.showSendError(user, 'first', false);
    chat.showSendError(user, 'second', false);
    var taps = 0;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: chat,
      child: MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(children: [
            for (final m in chat.messages.where((m) => m.isError))
              ChatFailureRow(
                message: m,
                onRetry: () {
                  taps++;
                  chat.prepareForRegeneration(chat.messages.indexOf(m), 'dynamic');
                },
              ),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(chat.messages.length, 4);
    expect(chat.messages[1].text, 'first');
    expect(chat.messages[2].attachmentPaths, ['a.png', 'b.png']);
    expect(chat.messages.last.isThinking, isTrue);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });
}
