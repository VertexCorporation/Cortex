import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:cortex/login/view/register.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('visible registration surfaces have equal gaps at different text scales', (tester) async {
    final shake = AnimationController(vsync: tester);
    addTearDown(shake.dispose);
    for (final scale in [1.0, 1.5]) {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: MediaQuery(
          data: MediaQueryData(size: const Size(390, 844), textScaler: TextScaler.linear(scale)),
          child: SingleChildScrollView(child: RegisterForm(
            isLoading: false, agreeToTerms: true,
            usernameShakeController: shake, emailShakeController: shake, passwordShakeController: shake,
            onInputChanged: () {}, onSubmit: (_, _, _) async {},
          )),
        )),
      ));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3));
      Rect field(int i) => tester.getRect(fields.at(i));
      expect(field(1).top - field(0).bottom,
          closeTo(field(2).top - field(1).bottom, .1));
      expect(tester.widget<TextField>(fields.at(1)).maxLength, isNull);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('provider mark and label stay centered together', (tester) async {
    for (final provider in ['Apple', 'Google']) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
        child: SizedBox(width: 380, child: ElevatedButton(
          onPressed: () {},
          child: ProviderLabel(const Icon(Icons.login, size: 22), provider),
        )),
      ))));
      final icon = tester.getRect(find.byIcon(Icons.login));
      final text = tester.getRect(find.text(provider));
      expect(text.left - icon.right, closeTo(8, .1));
      expect((icon.left + text.right) / 2,
          closeTo(tester.getCenter(find.byType(ElevatedButton)).dx, .1));
    }
  });
}
