import 'package:cortex/axon/inbox/panel/buttons.dart';
import 'package:cortex/axon/inbox/panel/view.dart';
import 'package:cortex/chat/flux.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/sections/account.dart';
import 'package:cortex/settings/data_sync/storage_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  test(
    'Flux persistence guards survive a mode change and a late response',
    () async {
      final id = chatId('abc', flux: true);
      expect(isFluxId(id), isTrue);
      expect(isFluxId(chatId('abc', flux: false)), isFalse);
      ChatStorageService.isFluxMode = false;
      expect(
        await ChatStorageService.saveConversation(id, 'private', []),
        isNull,
      );
      final message = Message(text: 'private', isUserMessage: false);
      await ChatStorageService.upsertMessage(id, 0, message);
      await ChatStorageService.saveCurrentMessages(id, [message]);
      await ChatStorageService.updateStoredMessage(id, message, 0);
      expect(
        await ChatStorageService.renameConversation(id, 'private'),
        isNull,
      );
    },
  );

  testWidgets('latest Axon panel wins even with three opens before a frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox())),
    );
    final context = tester.element(find.byType(Scaffold));
    final disposed = <String>[];
    ActionPanelController open(String name) => showActionPanel(
      context: context,
      touchPosition: const Offset(100, 100),
      onClosed: () => disposed.add(name),
      buttons: [
        ActionPanelButton(
          text: name,
          textColor: Colors.black,
          iconColor: Colors.black,
          onPressed: () {},
        ),
      ],
    );
    open('one');
    open('two');
    open('three');
    await tester.pumpAndSettle();
    expect(find.text('three'), findsOneWidget);
    expect(disposed, ['one', 'two']);
    open('four');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('four'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('four'), findsOneWidget);
    expect(find.text('three'), findsNothing);
    final closing = ActionPanelController.closeCurrent();
    await tester.pumpAndSettle();
    await closing;
    expect(ActionPanelController.visible, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320px profile keeps name and email on one line after loading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final name = 'Long name ' * 12;
    final email = '${'verylong' * 7}@example.com';
    Widget host(bool loading) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(18),
          child: ProfileHeader(
            name: name,
            email: email,
            photo: null,
            created: DateTime(2024, 4, 1),
            loading: loading,
            onCamera: () {},
            onGallery: () {},
            onRemove: null,
            onName: () {},
            onEmail: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    expect(find.byType(Shimmer), findsWidgets);
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    final date = find.text('Hesap oluşturulma tarihi: 1 Nisan 2024');
    expect(date, findsOneWidget);
    final calendar = find.byIcon(Icons.calendar_today_outlined);
    final left = tester.getTopLeft(calendar).dx;
    final right = tester.getTopRight(date).dx;
    expect((left + right) / 2, closeTo(160, 1));
    for (final field in [name, email]) {
      final text = tester.widget<Text>(find.text(field));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    }
    expect(find.byType(Shimmer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('usage updates retarget an opening bar from its current width', (
    tester,
  ) async {
    Widget bar(int a) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          child: StorageBar(
            segments: [
              StorageSegment(label: 'One', bytes: a, color: Colors.red),
              StorageSegment(label: 'Two', bytes: 100 - a, color: Colors.blue),
            ],
            totalLabel: '100',
          ),
        ),
      ),
    );
    double width() => tester
        .getSize(
          find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == Colors.red,
          ),
        )
        .width;
    await tester.pumpWidget(bar(80));
    await tester.pump(const Duration(milliseconds: 160));
    final before = width();
    await tester.pumpWidget(bar(15));
    expect(width(), closeTo(before, .01));
    await tester.pumpAndSettle();
    expect(width(), closeTo(45, .01));
  });
}
