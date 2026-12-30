import 'dart:io';

import 'package:cortex/appbar.dart';
import 'package:cortex/chat/messages/document_viewer.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final space in [false, true]) {
    testWidgets('Document uses a full page and shared controls (Space: $space)', (t) async {
      SharedPreferences.setMockInitialValues({});
      Preferences.instance.load(await SharedPreferences.getInstance());
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(ChangeNotifierProvider(
        create: (_) => ThemeProvider('dark'),
        child: MaterialApp(
          navigatorKey: nav,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(),
        ),
      ));
      await t.pumpAndSettle();
      final route = DocumentViewer.route(
        File('missing-attachment.txt').absolute.path,
        'Original name.txt',
        onShare: space ? () {} : null,
      );
      expect(route, isA<MaterialPageRoute<void>>());
      nav.currentState!.push(route);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      final bar = t.widget<CortexAppBar>(find.byType(CortexAppBar));
      expect(bar.leadingMode, CortexLeadingMode.back);
      expect(bar.titleText, 'Original name.txt');
      final l = AppLocalizations.of(t.element(find.byType(CortexAppBar)))!;
      expect(find.byTooltip(l.download), findsOneWidget);
      await t.tap(find.byType(AppBarButton).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(DocumentViewer), findsNothing);
    });
  }
}
