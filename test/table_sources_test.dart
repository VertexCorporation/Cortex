import 'package:cortex/brand/icon.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/screen/widgets/bottom/sources.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'weather table survives preprocessing and preserves following prose',
      (tester) async {
    const text = '''**İstanbul’da şu anki hava durumu**

| Özellik | Değer |
| --------------------------- | ------------------------------------------------------ |
| **Sıcaklık** | 84 °F ≈ 29 °C |
| **Hissedilen sıcaklık** | 87 °F ≈ 31 °C |
| **Gökyüzü** | Çoğunlukla güneşli / az bulutlu |
| **Nem** | %55‑61 |
| **Rüzgar** | 9‑10 mph (≈ 14‑16 km/h) kuzey‑kuzeydoğu (NNE) yönünden |
| **Basınç** | 29.81‑29.86 inHg |
| **Yağış ihtimali** | %1‑2 (neredeyse yok) |
| **Gün doğumu / gün batımı** | 06:21 AM / 07:52 PM |

### Kısa vadeli tahmin

- **18:00** – Çoğunlukla güneşli
''';
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
      child: Builder(
          builder: (context) => RichText(
                  text: TextSpan(
                children: parseText(context, text, isFinished: true),
              ))),
    ))));
    expect(find.byType(Table), findsOneWidget);
    expect(tester.widget<Table>(find.byType(Table)).children.length, 9);
    expect(find.textContaining('Kısa vadeli tahmin', findRichText: true),
        findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('one list combines server citations and visible links in answer order', () {
    final sources = messageSources(
      '[Guide](https://example.com/Function_(math)) and https://example.org/docs. '
      '`https://code.example` <think>https://private.example</think>\n'
      '```js\nhttps://code.example/hidden\n```\n'
      'https://example.com/Function_(math) '
      '[Download](https://executetool-o5h7dmtija-ew.a.run.app/files/test.pdf)',
      ['https://example.org/docs', {'link': 'https://example.org/docs', 'title': 'Docs'},
       {'url': 'javascript:void(0)'}, null],
    );
    expect(sources.map((s) => s.url), [
      'https://example.org/docs',
      'https://example.com/Function_(math)',
    ]);
    expect(sources.map((s) => s.title), ['Docs', 'Guide']);
  });

  testWidgets('named and raw links wrap with distinct Vertex arrows and no inline chip',
      (tester) async {
    const label = 'A descriptive page title longer than thirty characters';
    const raw = 'https://example.org/foo_(bar)/ara?q=örnek&lang=tr#bölüm';
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 180,
      child: Builder(builder: (context) => Text.rich(TextSpan(
        children: parseText(context, '[$label](https://example.org) and $raw.',
            fontSize: 16, isFinished: true),
      ))),
    ))));
    expect(find.byType(WebSearchSourcesWidget), findsNothing);
    final links = tester.widgetList<Text>(find.byType(Text))
        .map((t) => t.textSpan).whereType<TextSpan>()
        .expand((s) => s.children ?? const <InlineSpan>[])
        .whereType<TextSpan>()
        .where((s) => s.style?.decoration == TextDecoration.underline).toList();
    expect(links.map((s) => s.text), [label, raw]);
    expect(links.first.style?.fontWeight, FontWeight.bold);
    expect(links.last.style?.fontWeight, FontWeight.normal);
    expect(find.byType(VertexIcon), findsNWidgets(2));
    final arrows = tester.widgetList<Transform>(find.byType(Transform))
        .where((t) => t.child is VertexIcon).toList();
    expect(arrows.first.transform.entry(0, 0), 1);
    expect(arrows.last.transform.entry(0, 0), closeTo(.707, .001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sources pill uses the offline globe and opens one localized sheet',
      (tester) async {
    final sources = messageSources('[Docs](https://example.org/docs)', null);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Wrap(children: [
        const Icon(Icons.copy),
        WebSearchSourcesWidget(scale: 1, sources: sources),
      ])),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Kaynaklar'), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
    final button = find.descendant(of: find.byType(WebSearchSourcesWidget),
        matching: find.byType(InkWell));
    expect(tester.widget<InkWell>(button).splashFactory, InkRipple.splashFactory);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('example.org', findRichText: true), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
