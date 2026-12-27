import 'review_940.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/brand/mascot.dart';
import 'reveal_preview.dart';
import 'dart:async';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/plugins/model.dart';
import 'plugins_test.dart' as plugins;
import 'reasoning_reveal_presentation_test.dart' show pumpChatTile;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Render the real activity components with synthetic content, offline.
void main() {
  registerReview();
  registerRevealPreview();
  testWidgets('chat activity examples render at phone width', (tester) async {
    const export = bool.fromEnvironment('EXPORT_CHAT');
    final original = AppColors.currentTheme;
    addTearDown(() => AppColors.currentTheme = original);
    AppColors.currentTheme = 'dark';
    if (export) {
      for (final font in {
        'Inter': 'assets/fonts/inter/Inter-Regular.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
        'packages/font_awesome_flutter/FontAwesomeBrands':
            'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Brands-Regular-400.otf',
      }.entries) {
        await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
      }
    }

    const key = ValueKey('chat-example');
    Future<void> render(String name, List<Widget> children, {bool expand = false}) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
        home: Scaffold(body: Center(child: RepaintBoundary(
          key: key,
          child: Container(
            color: const Color(0xff0b0b0b),
            width: 360,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            child: DefaultTextStyle(
              style: const TextStyle(fontFamily: 'Inter', fontSize: 16,
                  height: 1.46, color: Color(0xfff4f4f5)),
              child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start, children: children),
            ),
          ),
        ))),
      ));
      await tester.pumpAndSettle();
      if (expand) {
        await tester.tap(find.byIcon(Icons.public));
        await tester.pumpAndSettle();
        expect(find.textContaining('docs.flutter.dev'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      if (!export) return;
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/chat-examples/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }

    const gap = SizedBox(height: 10);
    await render('Cortex-Gmail', [
      const Text('Son iletilerini kontrol edebilmem için Gmail erişimini onaylaman gerekiyor.'),
      gap,
      ToolActivityWidget(
        steps: const ['discover:Gmail'],
        activeTool: const ChatActivity('plugin:Gmail | Gelen kutusunu oku',
            ActivityState.approval).encode(),
      ),
    ]);
    await render('Cortex-GitHub', const [
      Text('Son değişiklikleri ve test sonuçlarını kontrol ettim.'),
      gap,
      ThinkingWidget(content: 'Değişiklik özeti', isFinished: true),
      ToolActivityWidget(steps: [
        'plugin:GitHub | Değişen dosyalar incelendi',
        'plugin:GitHub | Test sonuçları alındı',
        'run_python_code',
      ]),
      gap,
      Text('İki dosya değişmiş. Sohbet ekranındaki kaydırma testleri geçti.'),
    ]);
    await render('Cortex-Web', const [
      Text('Flutter’da animasyonları azaltma ayarını iki kaynaktan kontrol ettim.'),
      gap,
      WebActivityWidget(active: false, sources: [
        {'title': 'MediaQuery', 'url': 'https://api.flutter.dev/flutter/widgets/MediaQuery-class.html'},
        {'title': 'Erişilebilirlik', 'url': 'https://docs.flutter.dev/ui/accessibility'},
      ]),
      gap,
      Text('Kullanıcı hareketi azaltmayı seçtiğinde kaynak listesini animasyonsuz açabilirsin.'),
    ], expand: true);
    if (!export) return;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const clip = ValueKey('motion-frame');
    Future<void> frames(String name, int count, void Function(int) step) async {
      for (var i = 0; i < count; i++) {
        step(i);
        await tester.pump(const Duration(microseconds: 33333));
        expect(tester.takeException(), isNull);
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(clip));
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          try {
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            await File('build/chat-examples/$name-$i.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
      await tester.pumpWidget(const SizedBox());
    }

    final reply = Message(text: '', isUserMessage: false, isThinking: true, model: 'cortex/auto');
    await pumpChatTile(tester, message: reply, language: 'tr', capture: clip);
    await frames('header', 120, (i) {
      if (i == 49) reply.notifier.value = 'İşte bugünkü planın.';
      if (i == 80) reply.notifier.value = 'İşte bugünkü planın. <think>Saatleri kontrol ediyorum.</think>';
    });

    final draft = PluginDraft();
    final input = PluginTextController(draft, icon: (name) => pluginActivityIcon('plugin:$name'));
    final status = ValueNotifier<ActivityState?>(null);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      home: Scaffold(body: Center(child: RepaintBoundary(key: clip, child: Container(
        width: 390, height: 204, padding: const EdgeInsets.all(18),
        color: const Color(0xff0b0b0b),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: input, readOnly: true, showCursor: false,
            style: const TextStyle(fontSize: 16, fontFamily: 'Inter'),
            decoration: InputDecoration(
              filled: true, fillColor: const Color(0xff1b1b1b),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: Color(0xff383838))),
            )),
          const SizedBox(height: 14),
          ValueListenableBuilder<ActivityState?>(valueListenable: status,
            builder: (_, state, _) => state != null
              ? ToolActivityWidget(activity: ChatActivity('plugin:Gmail | Gelen kutusu', state, id: 'example'))
              : const SizedBox.shrink()),
        ]),
      )))),
    ));
    await frames('plugin', 168, (i) {
      if (i == 4) input.text = '@';
      if (i == 9) input.text = '@g';
      if (i == 13) input.text = '@gm';
      if (i == 23) {
        draft.select('u', plugins.gmail);
        input.value = plugins.value('@Gmail ');
      }
      if (i == 34) input.value = plugins.value('@Gmail ’');
      const suffix = 'den son iletiyi göster';
      if (i >= 36 && i < 36 + suffix.length) {
        input.value = plugins.value('@Gmail’${suffix.substring(0, i - 35)}');
      }
      if (i == 36 + suffix.length) status.value = ActivityState.approval;
      if (i == 89) status.value = ActivityState.running;
      if (i == 123) status.value = ActivityState.failed;
    });
    input.dispose();
    status.dispose();

    final searching = ValueNotifier(true);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      home: Scaffold(body: Center(child: RepaintBoundary(key: clip, child: Container(
        width: 390, height: 214, padding: const EdgeInsets.all(18),
        color: const Color(0xff0b0b0b),
        child: ValueListenableBuilder<bool>(valueListenable: searching,
          builder: (context, active, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('İki kaynağı karşılaştırıyorum.', style: TextStyle(fontSize: 16)),
              const SizedBox(height: 8),
              WebActivityWidget(active: active, sources: active ? const [] : const [
                {'title': 'Flutter', 'url': 'https://flutter.dev'},
                {'title': 'Dart', 'url': 'https://dart.dev'},
              ]),
            ],
          )),
      )))),
    ));
    await frames('web', 111, (i) {
      if (i == 32) searching.value = false;
      if (i == 55 || i == 94) {
        final ink = find.ancestor(of: find.byIcon(Icons.public), matching: find.byType(InkWell));
        tester.widget<InkWell>(ink.first).onTap!();
      }
    });
    searching.dispose();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      home: Scaffold(body: Center(child: RepaintBoundary(
        key: clip,
        child: Container(
          width: 390, height: 600, color: const Color(0xff0b0b0b),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CortexMascot(size: 20, color: Colors.white, pose: CortexPose.smile),
              SizedBox(width: 9), Text('Cortex', style: TextStyle(fontSize: 16)),
            ]),
            SizedBox(height: 24),
            Row(children: [
              VertexIcon(Icons.auto_stories_rounded, size: 21, color: Colors.white70),
              SizedBox(width: 9), Text('Hafıza güncellendi', style: TextStyle(fontSize: 15, color: Colors.white70)),
            ]),
            SizedBox(height: 9),
            ThinkingWidget(isFinished: true, content: 'Önce dairenin alanını yarıçaptan hesapladım. Ardından sonucu kod çalıştırarak kontrol ettim.'),
            WebActivityWidget(active: false, sources: [
              {'title': 'Circle', 'url': 'https://mathworld.wolfram.com/Circle.html'},
              {'title': 'Disk', 'url': 'https://en.wikipedia.org/wiki/Disk_(mathematics)'},
            ]),
            ToolActivityWidget(steps: ['calculate', 'run_python_code']),
            SizedBox(height: 14),
            Text('Yarıçapı 3 cm olan dairenin alanı yaklaşık 28,27 cm² olur.',
              style: TextStyle(fontSize: 17, height: 1.45)),
          ]),
        ),
      ))),
    ));
    await tester.pumpAndSettle();
    await frames('disclosure', 240, (i) {
      final thought = i == 24 || i == 138;
      if (thought || i == 83 || i == 189) {
        final ink = find.ancestor(
          of: find.byIcon(thought ? Icons.lightbulb_outline : Icons.public),
          matching: find.byType(InkWell),
        );
        tester.widget<InkWell>(ink.first).onTap!();
      }
    });


    final api = plugins.FakeApi();
    final pending = api.waits[''] = Completer<Json>();
    await tester.pumpWidget(plugins.host(Builder(builder: (context) =>
      Localizations.override(context: context, locale: const Locale('tr'),
        child: Theme(
          data: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter',
              colorScheme: const ColorScheme.dark(primary: Colors.white)),
          child: RepaintBoundary(key: clip, child: PluginPage(api: api)))))));
    await tester.pump();
    await frames('catalog', 99, (i) {
      if (i == 48) pending.completeError(TimeoutException('offline'));
    });

  });
}
