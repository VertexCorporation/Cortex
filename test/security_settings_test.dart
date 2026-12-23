import 'package:cortex/settings/preferences.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/sections/user.dart';
import 'package:cortex/settings/services/recent_auth.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Preview masking survives reload and a failed native change', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = Preferences.instance..load(store);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <bool>[];
    messenger.setMockMethodCallHandler(Preferences.platform, (call) async {
      expect(call.method, 'maskPreview');
      calls.add(call.arguments as bool);
      if (call.arguments == false) throw PlatformException(code: 'unavailable');
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(Preferences.platform, null),
    );
    await prefs.apply({Pref.privacy: 1});
    await expectLater(
      prefs.apply({Pref.privacy: 0}),
      throwsA(isA<PlatformException>()),
    );
    prefs.load(store);
    expect(Pref.privacy.enabled, isTrue);
    await prefs.syncPreview();
    expect(calls, [true, false, true]);
  });
  Widget app(Widget child) => MaterialApp(
    locale: const Locale('tr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
  for (final mode in ['dark', 'light']) {
    testWidgets(
      'Security actions follow sign-in method and open privacy at 320px in $mode',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 640);
        addTearDown(t.view.reset);
        AppColors.currentTheme = mode;
        addTearDown(() => AppColors.currentTheme = 'light');
        var changes = 0;
        for (final n in [3, 2, 1]) {
          await t.pumpWidget(
            app(
              SecurityRows(
                signedIn: n > 1,
                password: n == 3,
                verified: false,
                address: 'long-account-address@example.com',
                email: () {},
                change: () => changes++,
              ),
            ),
          );
          await t.pumpAndSettle();
          final rows = find.byType(SettingRow);
          expect(t.widget<SettingRow>(rows.first).icon, Icons.shield_outlined);
          expect(rows, findsNWidgets(n + 1));
          if (n == 3) await t.tap(rows.at(2));
          await t.tap(rows.last);
          await t.pumpAndSettle();
          expect(find.byType(PanelButton), findsOneWidget);
          Navigator.of(t.element(find.byType(PanelButton))).pop();
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
        expect(changes, 1);
      },
    );
  }
  testWidgets('Reauthentication requires masked input and can be cancelled', (
    t,
  ) async {
    await t.pumpWidget(app(const PasswordChallenge('test@example.com')));
    await t.pumpAndSettle();
    final text = find.byType(TextField);
    final input = t.widget<TextField>(text);
    expect(input.obscureText, isTrue);
    expect(input.enableSuggestions, isFalse);
    expect(input.enableIMEPersonalizedLearning, isFalse);
    expect(t.widget<PanelButton>(find.byType(PanelButton)).tap, isNull);
    await t.enterText(text, 'test-only');
    await t.pump();
    expect(t.widget<PanelButton>(find.byType(PanelButton)).tap, isNotNull);
    await t.tap(find.byType(TextButton));
    await t.pumpAndSettle();
    expect(find.byType(PasswordChallenge), findsNothing);
  });
}
