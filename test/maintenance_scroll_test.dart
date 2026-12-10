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
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -230));
    await tester.pumpAndSettle();
    expect(
      find.text('Im Offline-Modus fortfahren').hitTestable(),
      findsOneWidget,
    );
  });
}
