// Exported by the chat preview job only. Both implementations see exactly
// the same append-only chunks and frame clock; no live user data is involved.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cortex/brand/mascot.dart';
import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_text.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_timeline.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/chat/messages/markdown/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reveal_baseline/reveal_text.dart' as old;
import 'reveal_baseline/reveal_timeline.dart' as old;

void registerRevealPreview() {
  if (!const bool.fromEnvironment('EXPORT_CHAT')) return;
  testWidgets('capture old and new Flutter paragraphs with identical input', (tester) async {
    final theme = AppColors.currentTheme;
    AppColors.currentTheme = 'dark';
    addTearDown(() => AppColors.currentTheme = theme);
    await (FontLoader('Inter')..addFont(rootBundle.load('assets/fonts/inter/Inter-Regular.ttf'))).load();
    final before = old.RevealTimeline()..reset('', complete: false);
    final after = RevealTimeline()..reset('', complete: false);
    final frame = ValueNotifier(0);
    const capture = ValueKey('comparison');
    const first = 'Güneş battıktan sonra gökyüzü neden bir süre daha aydınlık kalır? ';
    const burst = 'Güneş ufkun altına indiğinde bile atmosferin üst katmanları hâlâ ışık alır. ';
    const last = 'Havadaki küçük parçacıklar bu ışığı her yöne saçar. İşte bu kısa geçişe alacakaranlık diyoruz.';
    const answer = '$first\n$burst$last';
    const accent = Color(0xff86e5ce);
    const white = Color(0xfff1f2f5);
    const muted = Color(0xffa4a9b3);
    Widget label(String text, double size, Color color) => Text(text,
        style: TextStyle(fontFamily: 'Inter', color: color, fontSize: size, height: 1.12));
    Widget panel(bool fresh) {
      final color = fresh ? accent : muted;
      return Expanded(child: Container(
        height: 302,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xff0c0d0f),
          border: Border.all(color: color.withValues(alpha: .26)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CortexMascot(size: 18, color: white, pose: CortexPose.smile),
            const SizedBox(width: 8),
            label('Cortex', 14, white),
            const Spacer(),
            label(fresh ? 'YENİ' : 'ESKİ', 12, color),
          ]),
          const SizedBox(height: 17),
          AnimatedBuilder(
            animation: fresh ? after : before,
            builder: (context, _) {
              final text = fresh ? after.visibleText : before.visibleText;
              final spans = TextSpan(
                style: const TextStyle(fontFamily: 'Inter', height: 1.45, fontSize: 16, color: white),
                children: parseText(context, text, fontSize: 16,
                    isFinished: fresh ? after.visualComplete : before.visualComplete),
              );
              return SizedBox(width: double.infinity, child: AnimatedSize(
                duration: const Duration(milliseconds: 155),
                alignment: AlignmentDirectional.topStart,
                curve: Curves.easeOutCubic,
                child: fresh
                    ? RevealText(timeline: after, text: spans, anticipateWrap: true)
                    : old.RevealText(timeline: before, text: spans, anticipateWrap: true),
              ));
            },
          ),
        ]),
      ));
    }

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark().copyWith(platform: TargetPlatform.android),
      home: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Inter', fontSize: 16, height: 1.45, color: white),
        child: Center(child: RepaintBoundary(
        key: capture,
        child: Container(
          color: const Color(0xff151619), width: 720, height: 405,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Column(children: [
            Row(children: [
              label('Yanıt akışı', 20, white),
              const Spacer(),
              ValueListenableBuilder<int>(valueListenable: frame, builder: (_, i, _) =>
                label(i < 265 ? 'Yavaş giriş' : i < 335 ? 'Kısa duraklama' :
                  i < 410 ? 'Hızlı giriş' : i < 636 ? 'Düzenli giriş' : 'Tamamlandı', 13, accent)),
            ]),
            const SizedBox(height: 13),
            Row(children: [panel(false), const SizedBox(width: 12), panel(true)]),
            const Spacer(),
            ValueListenableBuilder<int>(valueListenable: frame, builder: (_, i, _) =>
              LinearProgressIndicator(value: i / 719, minHeight: 2, color: accent,
                backgroundColor: const Color(0xff373a41))),
            const SizedBox(height: 8),
            Row(children: [label('Aynı metin  /  Aynı veri akışı', 11, muted),
              const Spacer(), label('Flutter  •  1×', 11, muted)]),
          ]),
        ),
      ))),
    ));
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(capture));
    const tick = Duration(microseconds: 16667);
    final output = Directory('build/chat-examples')..createSync(recursive: true);
    var sent = 0;
    for (var i = 0; i < 720; i++) {
      frame.value = i;
      final count = i < 24 ? 0 : i < 265 ? (i - 24) ~/ 14 * 4 :
          i < 335 ? first.length : i < 410 ? first.length + 1 + burst.length :
          first.length + 1 + burst.length + ((i - 410) ~/ 11 + 1) * 5;
      final limit = i < 335 ? first.length : answer.length;
      final end = count.clamp(sent, limit);
      if (end != sent) {
        sent = end;
        final value = answer.substring(0, sent);
        before.accept(value, complete: value == answer);
        after.accept(value, complete: value == answer);
      }
      before.advance(tick);
      after.advance(tick);
      if (after.visibleText.contains('geçişe a')) {
        expect(after.visibleText, contains('geçişe alacakaranlık'));
      }
      await tester.pump(tick);
      if (i.isEven) continue;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        await File('${output.path}/typing-${i ~/ 2}.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    }
    expect(before.visibleText, answer);
    expect(after.visibleText, answer);
    await tester.pumpWidget(const SizedBox.shrink());
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    // Flutter tests default to Ahem. Load the same math families as the app.
    final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final family = entry['family'] as String;
      if (!family.contains('flutter_math') && !family.contains('KaTeX')) continue;
      final loader = FontLoader(family);
      for (final font in entry['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
    const example = r'Çemberin yarıçapı \(r = 3\) cm olsun.' '\n'
        r'Alanı şöyle hesaplarız.' '\n'
        r'\[' '\n' r'A = \pi r^2 = 9\pi' '\n' r'\]' '\n'
        r'Yaklaşık sonuç $28{,}27$ cm².';
    after.reset('', complete: false);
    frame.value = 0;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Inter'),
      home: Scaffold(body: Center(child: RepaintBoundary(
        key: capture,
        child: Container(
          color: const Color(0xff151619), width: 720, height: 405,
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              label('Araçlar ve matematik', 20, white),
              const Spacer(), label('Flutter  •  1×', 12, muted),
            ]),
            const SizedBox(height: 18),
            Expanded(child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: const Color(0xff0c0d0f),
                borderRadius: BorderRadius.circular(18)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 245, child: ValueListenableBuilder<int>(
                  valueListenable: frame,
                  builder: (_, i, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    label('İşlemler', 15, accent),
                    const SizedBox(height: 20),
                    if (i >= 12) const ActivityFade(child: ThinkingWidget(
                      content: 'Alan formülünü kontrol ediyorum.', isFinished: true)),
                    const SizedBox(height: 12),
                    if (i >= 43) const WebActivityWidget(active: false, sources: [
                      {'title': 'Circle', 'url': 'https://mathworld.wolfram.com/Circle.html'},
                    ]),
                    const SizedBox(height: 12),
                    if (i >= 75) const ToolActivityWidget(steps: ['calculate']),
                    const SizedBox(height: 12),
                    if (i >= 101) const ToolActivityWidget(steps: ['run_python_code']),
                  ]),
                )),
                const VerticalDivider(width: 40),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    CortexMascot(size: 18, color: white, pose: CortexPose.smile),
                    SizedBox(width: 8), Text('Cortex'),
                  ]),
                  const SizedBox(height: 20),
                  AnimatedBuilder(animation: after, builder: (context, _) => SizedBox(
                    width: double.infinity,
                    child: RevealText(timeline: after, anticipateWrap: true,
                      text: TextSpan(style: const TextStyle(fontFamily: 'Inter', fontSize: 17,
                        height: 1.48, color: white), children: parseText(context, after.displayText,
                        fontSize: 17, isFinished: after.visualComplete))),
                  )),
                ])),
              ]),
            )),
            const SizedBox(height: 15),
            ValueListenableBuilder<int>(valueListenable: frame, builder: (_, i, _) =>
              LinearProgressIndicator(value: i / 299, minHeight: 2, color: accent,
                backgroundColor: const Color(0xff373a41))),
          ]),
        ),
      ))),
    ));
    final demo = tester.renderObject<RenderRepaintBoundary>(find.byKey(capture));
    const dt = Duration(microseconds: 33333);
    for (var i = 0; i < 300; i++) {
      frame.value = i;
      final end = ((i - 106) * 0.85).floor().clamp(0, example.length);
      after.accept(example.substring(0, end), complete: end == example.length);
      after.advance(dt);
      await tester.pump(dt);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await demo.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        await File('build/chat-examples/effects-$i.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    }
    expect(find.byType(SafeMathTex), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox.shrink());
    before.dispose();
    after.dispose();
    frame.dispose();
  }, timeout: const Timeout(Duration(minutes: 6)));
}
