import 'package:cortex/chat/messages/plugin_activity_label.dart';
import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

Widget host(Widget child) => MaterialApp(
  locale: const Locale('tr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: MediaQuery(
      data: const MediaQueryData(
        disableAnimations: true,
        textScaler: TextScaler.linear(1.45),
      ),
      child: SizedBox(width: 280, child: SingleChildScrollView(child: child)),
    ),
  ),
);

void main() {
  test('all interface languages have sentences for every plugin outcome', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final state in ActivityState.values) {
        for (final discover in [true, false]) {
          String label(String code) => pluginActivityLabel(
              code, 'Gmail', discover ? '' : 'Inbox', state, discovery: discover);
          final value = label(locale.languageCode);
          expect(value, contains('Gmail'));
          expect(value, isNot(contains('|')));
          if (locale.languageCode != 'en') expect(value, isNot(label('en')));
        }
      }
    }
    expect(pluginActivityLabel('en', 'Gmail', '', ActivityState.failed),
        'Tried Gmail but the action failed');
    expect(pluginActivityLabel('tr', 'Gmail', '', ActivityState.failed),
        'Gmail ile işlem başlatıldı ancak tamamlanamadı');
  });

  test('legacy rows and outcome states survive a round trip', () {
    for (final state in ActivityState.values) {
      final row = ChatActivity(
        'plugin:Gmail · Mesajları listele',
        state,
        id: 't:1',
      );
      final decoded = ChatActivity.decode(row.encode());
      expect(decoded.state, state);
      expect(decoded.name, row.name);
      expect(decoded.id, 't:1');
    }
    expect(ChatActivity.decode('calculate').state, ActivityState.done);
    expect(ChatActivity.decode('step:{').state, ActivityState.failed);
    expect(
      ChatActivity.result('cortex_plugin_action_1', 'User declined. Stop'),
      ActivityState.denied,
    );
    expect(
      ChatActivity.result(
        'cortex_plugin_action_1',
        'Action outcome unknown. Check',
      ),
      ActivityState.uncertain,
    );
    expect(
      ChatActivity.result('cortex_plugin_discover', '{"actions":{}}'),
      ActivityState.failed,
    );
    expect(
      ChatActivity.result('calculate', 'Error: timeout'),
      ActivityState.failed,
    );
  });

  testWidgets('reopened plugin rows get distinct offline icons', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const ToolActivityWidget(
          steps: ['plugin:Gmail · Inbox', 'plugin:GitHub • Issues'],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.mail_outline), findsOneWidget);
    expect(find.byType(FaIcon), findsOneWidget);
    expect(find.text('Gmail kullanıldı (Inbox)'), findsOneWidget);
    expect(find.text('GitHub kullanıldı (Issues)'), findsOneWidget);
  });

  testWidgets('every completed step stays visible, even repeated tools', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        ToolActivityWidget(
          steps: [
            'run_python_code',
            'calculate',
            'calculate',
            const ChatActivity(
              'plugin:Gmail · Send',
              ActivityState.denied,
              id: 'a',
            ).encode(),
          ],
          activeTool: const ChatActivity(
            'plugin:Gmail · Search',
            ActivityState.approval,
            id: 'b',
          ).encode(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.terminal), findsOneWidget);
    expect(find.byIcon(Icons.calculate_outlined), findsNWidgets(2));
    expect(find.byType(PluginIcon), findsNWidgets(2));
    expect(find.textContaining('izin verilmedi'), findsOneWidget);
    expect(find.text('Gmail için onay bekleniyor (Search)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'source links expand without ink splashes, invalid links stay hidden',
    (tester) async {
      await tester.pumpWidget(
        host(
          const WebActivityWidget(
            active: false,
            sources: [
              {'link': 'https://example.org/path', 'title': 'Örnek'},
              'https://example.org/path',
              'javascript:bad',
              'https://user@example.org/',
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('(1)'), findsOneWidget);
      expect(find.textContaining('example.org'), findsNothing);
      await tester.tap(find.byIcon(Icons.public));
      await tester.pumpAndSettle();
      expect(find.text('Örnek (example.org)'), findsOneWidget);
      for (final ink in tester.widgetList<InkWell>(find.byType(InkWell))) {
        expect(ink.splashFactory, NoSplash.splashFactory);
      }
      await tester.tap(find.byIcon(Icons.public));
      await tester.pumpAndSettle();
      expect(find.textContaining('example.org'), findsNothing);
    },
  );
}
