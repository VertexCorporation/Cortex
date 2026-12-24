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
  });
}
