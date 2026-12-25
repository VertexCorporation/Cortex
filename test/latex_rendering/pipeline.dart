part of '../latex_rendering_test.dart';

// parseText runs the real block + inline pipeline the chat tiles use;
// mounting the result in a RichText also exercises real layout so a
// WidgetSpan that throws would surface here, not just in production.
// [isFinished] mirrors the production call sites: false while the SSE
// stream is still live (provisional streaming layer active), true for a
// finalized message (finalized rules only).
Future<List<InlineSpan>> parseFull(WidgetTester tester, String text,
    {bool isFinished = false}) async {
  var spans = <InlineSpan>[];
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) {
          spans = parseText(context, text, isFinished: isFinished);
          return RichText(text: TextSpan(children: spans));
        },
      ),
    ),
  ));
  await tester.pump();
  return spans;
}

List<SafeMathTex> collectMath(List<InlineSpan> spans) {
  final found = <SafeMathTex>[];
  for (final span in spans) {
    if (span is WidgetSpan && span.child is SafeMathTex) {
      found.add(span.child as SafeMathTex);
    } else if (span is TextSpan && span.children != null) {
      found.addAll(collectMath(span.children!));
    }
  }
  return found;
}

String collectText(List<InlineSpan> spans) {
  final buffer = StringBuffer();
  for (final span in spans) {
    if (span is TextSpan) {
      if (span.text != null) buffer.write(span.text);
      if (span.children != null) {
        buffer.write(collectText(span.children!));
      }
    }
  }
  return buffer.toString();
}
