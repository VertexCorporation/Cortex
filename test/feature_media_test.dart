import 'package:cortex/chat/screen/widgets/bottom/panels/features/sheet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('four short labels stay in their controls on a compact screen', (tester) async {
    final picked = <String>[];
    Widget build(bool available, bool ultra) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      home: Scaffold(body: Center(child: SizedBox(width: 284,
        child: FeatureMediaRow(
          isSelected: (type) => type == 'audio',
          canGenerate: (_) => available,
          isUltra: ultra,
          onPick: (type, cost) => picked.add('$type/$cost'),
        ),
      ))),
    );
    await tester.pumpWidget(build(true, true));
    await tester.pumpAndSettle();
    for (final entry in const {
      'image':'Görüntü', 'video':'Video', 'music':'Müzik', 'audio':'Ses',
    }.entries) {
      final button = find.byKey(ValueKey('feature_${entry.key}'));
      expect(find.descendant(of: button, matching: find.text(entry.value)), findsOneWidget);
      await tester.tap(button);
    }
    expect(picked, ['image/image', 'video/video', 'music/speech', 'audio/speech']);
    expect(tester.takeException(), isNull);
    picked.clear();
    await tester.pumpWidget(build(false, true));
    await tester.tap(find.text('Müzik'));
    await tester.tap(find.text('Video'));
    expect(picked, isEmpty);
    await tester.pumpWidget(build(false, false));
    await tester.tap(find.text('Video'));
    expect(picked, ['video/video']);
  });
}
