import 'package:flutter/services.dart';
import 'package:cortex/brand/look.dart';
import 'package:cortex/settings/sections/cortex_editor.dart';
import 'package:cortex/settings/sections/memory_tools.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/providers/memory.dart';
import 'package:cortex/settings/sections/personalization.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = Preferences.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs.load(await SharedPreferences.getInstance());
  });

  test('neutral profile changes no prompt and keeps existing behavior', () {
    expect(Pref.values.length, 31);
    expect(prefs.instruction, '');
    expect(
      Pref.keyboard.enabled && Pref.read.enabled && Pref.follow.enabled,
      true,
    );
    expect(Pref.privacy.enabled || Pref.wifi.enabled, false);
    expect(Preferences.copyText('**Hi**'), '**Hi**');
  });

  test(
    'independent writes survive reload and all choices are bounded',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Preferences.platform, (call) async {
        expect(call.method, "maskPreview");
        expect(call.arguments, true);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(Preferences.platform, null),
      );
      await Future.wait([
        for (final p in Pref.values) prefs.apply({p: p.count - 1}),
      ]);
      prefs.load(await SharedPreferences.getInstance());
      for (final p in Pref.values) {
        expect(p.value, p.count - 1, reason: p.name);
      }
      expect(Pref.replyLanguage.count, languageNames.length);
      expect(Pref.dictation.count, languageCodes.length);
      expect(prefs.instruction, contains(languageNames.last));
      expect(
        PromptFirewall.sanitizeCustomInstruction(prefs.instruction),
        prefs.instruction,
      );
      expect(prefs.font, greaterThan(1));
      expect(prefs.rate, 1.2);
      await expectLater(prefs.apply({Pref.font: 99}), throwsRangeError);
      await prefs.apply({Pref.font: 0});
      expect(prefs.font, lessThan(1));
    },
  );

  test('ignores corrupt keys and unknown preferences', () async {
    final store = await SharedPreferences.getInstance();
    await store.setString(
      Preferences.key,
      '{"tone":-3,"unknown":1,"dictation":1000,"space":2}',
    );
    prefs.load(store);
    expect(Pref.space.value, 2);
    expect(prefs.instruction, '');
    expect(Pref.dictation.value, 0);
  });

  test('plain copy leaves fenced code unchanged', () async {
    await prefs.apply({Pref.plain: 1});
    expect(
      Preferences.copyText('## **One**\n[Two](url)\n```dart\nx_y_z * 2\n```'),
      'One\nTwo\nx_y_z * 2',
    );
  });

  test('timestamps survive tokens, edits and SQLite round trip', () {
    final msg = Message(text: 'hi', isUserMessage: false, sentAt: 123456);
    final edited = msg.copyWith(text: 'hey').copyWithText('hello');
    expect(Message.fromMap(edited.toMap()).sentAt, 123456);
    expect(Message.fromMap(edited.toMap()..remove('ts')).sentAt, isNull);
  });
  Widget harness(Widget body, {double scale = 1}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('tr'),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: Scaffold(body: body),
  );

  testWidgets('discard and save are distinct, appearance values persist', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () =>
                openPreferences(ctx, PreferencePage.appearance, 'Görünüm'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final save in [false, true]) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Büyük'));
      await tester.pumpAndSettle();
      final preview = tester.widget<Text>(find.textContaining('Bir konu seç'));
      expect(preview.style?.fontSize, 18.5);
      if (save) {
        await tester.ensureVisible(find.text('Kaydet'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kaydet'));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.text('Kaydet'), findsNothing);
      expect(Pref.font.value, save ? 2 : 1);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('all five panels support a compact screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final page in PreferencePage.values) {
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => openPreferences(ctx, page, 'Seçenekler'),
              child: const Text('open'),
            ),
          ),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page.name);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text("Seçenekler"), findsNothing);
    }
  });

  testWidgets('memory entries are independent and survive a keyboard inset', (
    tester,
  ) async {
    final memory = UserMemoryProvider();
    await tester.pumpWidget(
      harness(
        ChangeNotifierProvider.value(
          value: memory,
          child: const PersonalizationSection(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await memory.addMemory('Bir');
    await tester.tap(find.text('Hafıza'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bilgi ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'İki');
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(memory.memoryList, ['Bir', 'İki']);
    await tester.tap(find.text('Bir'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(memory.memoryList, ['İki']);
    expect(tester.takeException(), isNull);
  });

  test(
    'all Cortex sections offer nine choices and support every locale',
    () async {
      for (final key in [
        Pref.cortexEyes,
        Pref.cortexFrames,
        Pref.cortexHat,
        Pref.cortexColor,
      ]) {
        expect(key.count, 9);
      }
      for (final locale in AppLocalizations.supportedLocales) {
        final l = await AppLocalizations.delegate.load(locale);
        expect(l.memoryPrompt(456), contains('456'));
        expect(l.memoryCharacters(125, 512), contains('125 / 512'));
        expect(l.restoreOldWarning('Sample'), contains('Sample'));
        expect(l.memoryPaste, isNotEmpty);
        expect(l.pasteMemory, isNot(contains('JSON')));
        expect({l.lookEyes, l.lookFrames, l.lookExtras, l.lookColor}.length, 4);
      }
    },
  );

  testWidgets('Cortex previews are drafts until confirmed', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(
        const Column(
          children: [
            CortexSetting(),
            HomeCortex(size: 56, ink: Colors.black),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Cortex'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Gözler 2'));
    await tester.pumpAndSettle();
    expect(Pref.cortexEyes.value, 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(Pref.cortexEyes.value, 0);
    await tester.tap(find.text('Cortex'));
    await tester.pumpAndSettle();
    for (final tab in ['Gözler', 'Gözlük', 'Aksesuar', 'Renk']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('$tab 2'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Kişiselleştir'), findsOneWidget);
    expect(find.text('Sıfırla'), findsOneWidget);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    prefs.load(await SharedPreferences.getInstance());
    await tester.pumpAndSettle();
    expect(currentLook(), (eyes: 1, frames: 1, hat: 1, color: 1));
    expect(
      tester
          .widget<LookPreview>(
            find.descendant(
              of: find.byType(HomeCortex),
              matching: find.byType(LookPreview),
            ),
          )
          .look,
      currentLook(),
    );
    await tester.tap(find.text('Cortex'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sıfırla'));
    await tester.pumpAndSettle();
    expect(currentLook().hat, 1);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(currentLook(), (eyes: 0, frames: 0, hat: 0, color: 0));
  });

  testWidgets('paste imports unique lines and protects remaining capacity', (
    tester,
  ) async {
    final m = UserMemoryProvider();
    await tester.pumpWidget(harness(MemoryTools(m)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hafızayı içe aktar'));
    await tester.pumpAndSettle();
    expect(find.text('Kopyala'), findsOneWidget);
    expect(find.textContaining('0 bilgi'), findsNothing);
    expect(find.textContaining('/ 2048'), findsNothing);
    expect(find.byIcon(Icons.download_rounded), findsNothing);
    expect(find.text('Dosya seç'), findsNothing);
    await tester.enterText(
      find.byType(TextField),
      "${'a' * 2040}\n${'b' * 20}",
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), '');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return {'text': '- Türkçe konuşuyorum.\n2. Çay severim.\nÇay severim.'};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final paste = find.text('Yapıştır');
    final field = tester.getRect(find.byType(TextField));
    expect(
      tester
          .getRect(
            find.ancestor(of: paste, matching: find.bySubtype<TextButton>()),
          )
          .top,
      greaterThanOrEqualTo(field.bottom),
    );
    expect(tester.getCenter(paste).dx, greaterThan(field.center.dx));
    await tester.ensureVisible(paste);
    await tester.pumpAndSettle();
    await tester.tap(paste);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(m.memoryList, ['Türkçe konuşuyorum.', 'Çay severim.']);
    expect(m.details('Çay severim.')?['source'], 'import');
  });
}
