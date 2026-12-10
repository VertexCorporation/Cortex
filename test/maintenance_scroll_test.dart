import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/maintenance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('German offline action is reachable on a short screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 240));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MaintenanceScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    await tester.scrollUntilVisible(find.byType(TextButton), 100);
    await tester.pumpAndSettle();
    expect(
      find.text('Im Offline-Modus fortfahren').hitTestable(),
      findsOneWidget,
    );
  });
}
