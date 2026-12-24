import 'dart:async';

import 'package:cortex/chat/services/voice_catalog.dart';
import 'package:cortex/chat/services/tts_remote.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('catalog tolerates aliases, trims and deduplicates ids', () {
    expect(
      parseVoices([
        {'voice_id': ' A '},
        {'voiceId': 'A'},
        null,
      ]).single.id,
      'A',
    );
    expect(parseVoices({'A': 'Ada'}).single.name, 'Ada');
    expect(() => parseVoices([{}]), throwsFormatException);
  });
  test('published voices recover from unavailable or empty Firestore', () async {
    final published = {
      'voices': [
        {'id': 'a', 'name': 'Ada'},
      ],
    };
    for (final data in [null, <String, dynamic>{'voices': []}]) {
      final result = await readPublishedVoices(
        () async => (data: data, cached: false),
        () async => published,
      );
      expect(result.data, published);
    }
    final recovered = await readPublishedVoices(
      () async => throw TimeoutException('offline'),
      () async => published,
    );
    expect(recovered.data, published);
    var calls = 0;
    final cached = await readPublishedVoices(
      () async => (data: published, cached: true),
      () async {
        calls++;
        return null;
      },
    );
    expect(cached.cached, isTrue);
    expect(calls, 0);
  });

  test('retry, cache, selection, restart and retirement reach TTS', () async {
    VoiceSnapshot response = (data: {'voices': []}, cached: false);
    var offline = false;
    Future<VoiceSnapshot> read() async {
      if (offline) throw TimeoutException('offline');
      return response;
    }

    final catalog = VoiceCatalogProvider(read: read);
    await catalog.load();
    expect(catalog.voices, isEmpty);
    response = (
      data: {
        'voices': {'a': 'Ada', 'b': 'Bob'},
        'defaultVoiceId': 'b',
      },
      cached: false,
    );
    await catalog.load();
    expect(RemoteTtsService.instance.activeVoiceId, 'b');
    expect(await catalog.select('a'), isTrue);
    expect(await catalog.select('unknown'), isFalse);
    catalog.dispose();
    offline = true;
    final next = VoiceCatalogProvider(read: read);
    await next.load();
    expect(next.error, VoiceLoadError.network);
    expect(RemoteTtsService.instance.activeVoiceId, 'a');
    offline = false;
    response = (
      data: {
        'voices': {'b': 'Bob'},
      },
      cached: true,
    );
    await next.load(force: true);
    expect(next.selectedVoiceId, 'a');
    response = (data: {'voices': 42}, cached: false);
    await next.load(force: true);
    expect(next.error, VoiceLoadError.server);
    expect(next.voices.single.id, 'b');
    response = (
      data: {
        'voices': {'b': 'Bob'},
      },
      cached: false,
    );
    await next.load(force: true);
    expect(next.error, isNull);
    expect(next.selectedVoiceId, isNull);
    expect(
      (await SharedPreferences.getInstance()).containsKey('selected_voice_id'),
      isFalse,
    );
    next.dispose();
  });
  test(
    'accessory survives reload independently of both normal colors',
    () async {
      final prefs = Preferences.instance;
      final store = await SharedPreferences.getInstance();
      prefs.load(store);
      await prefs.apply({Pref.accent: 2, Pref.cortexColor: 3});
      await prefs.apply({Pref.accessory: 8});
      prefs.load(store);
      expect(
        [Pref.accent.value, Pref.cortexColor.value, Pref.accessory.value],
        [2, 3, 8],
      );
      expect(List.generate(9, AppColors.accessoryAt).toSet(), hasLength(9));
    },
  );
  testWidgets('counter counts graphemes and disappears without a limit', (
    tester,
  ) async {
    final c = TextEditingController(text: '👩‍💻e\u0301');
    addTearDown(c.dispose);
    Widget field(int? n) => MaterialApp(
      home: Scaffold(
        body: AccountField(
          controller: c,
          label: 'Name',
          kind: AccountFieldKind.text,
          enabled: true,
          changed: () {},
          maxLength: n,
        ),
      ),
    );
    await tester.pumpWidget(field(10));
    expect(find.text('2/10'), findsOneWidget);
    c.text = '🇹🇷';
    await tester.pump();
    expect(find.text('1/10'), findsOneWidget);
    await tester.pumpWidget(field(null));
    expect(find.text('1/10'), findsNothing);
  });
  testWidgets('root notices deduplicate and replace with an undo action', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    final service = IntrovertNotificationService(navigatorKey: key);
    var taps = 0;
    await tester.pumpWidget(
      Provider.value(
        value: service,
        child: MaterialApp(navigatorKey: key, home: const Scaffold()),
      ),
    );
    service.showNotification(message: 'Saved');
    service.showNotification(message: 'Saved');
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    IntrovertNotificationService.show(
      key.currentContext!,
      'Hidden',
      label: 'Undo',
      onPressed: () => taps++,
    );
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(find.text('Hidden'), findsNothing);
  });
}
