import 'package:cortex/brand/icon.dart';
import 'package:cortex/security/device_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final language in ['tr', 'en']) {
    for (final theme in [Brightness.dark, Brightness.light]) {
      testWidgets('Device summary $language $theme narrow and wide', (
        tester,
      ) async {
        for (final width in [275.0, 620.0]) {
          final compact = width < 300;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: theme),
              locale: Locale(language),
              supportedLocales: const [Locale('tr'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.6),
                  ),
                  child: SizedBox(
                    width: width,
                    child: DeviceSummary(
                      lockedOnExit: compact ? 1 : null,
                      privatePreview: compact,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(VertexIcon), findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(
            find.text(
              compact
                  ? (language == 'tr'
                        ? '1 dakika sonra kilitlenir'
                        : 'Locks after 1 minute')
                  : (language == 'tr'
                        ? 'Uygulama kilidi kapalı'
                        : 'App lock is off'),
            ),
            findsOneWidget,
          );
        }
      });
    }
  }
}
