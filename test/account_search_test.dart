import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/app.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:cortex/login/view/register.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/sheet_motion.dart';
import 'package:cortex/settings/widgets/grouped_button.dart';
import 'package:cortex/startup/welcome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Legal notice wraps on small phones and opens without a checkbox', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AccountLegalNotice(onPressed: () => opened++)),
    ));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(AccountLegalNotice)))!;
    expect(find.byType(Checkbox), findsNothing);
    await tester.tap(find.text(l.welcomeLegal));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tall content fits a short fixed viewport without scrolling', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(
        width: 300, height: 250,
        child: FixedAuthLayout(child: Column(children: [
          Text('First'), SizedBox(height: 500), Text('Last'),
        ])),
      )),
    ));
    final last = find.text('Last');
    expect(last.hitTestable(), findsOneWidget);
    final before = tester.getCenter(last);
    await tester.drag(last, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(tester.getCenter(last), before);
    expect(find.byType(Scrollable), findsNothing);
  });

  for (final compact in [true, false]) {
    testWidgets('Account panel rises and reverses, compact=$compact', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final motion = WelcomeMotion();
      final registering = ValueNotifier(false);
      final nav = GlobalKey<NavigatorState>();
      addTearDown(motion.dispose);
      addTearDown(registering.dispose);
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(),
      ));
      nav.currentState!.push(WelcomeRoute(
        (_) => ValueListenableBuilder<bool>(
          valueListenable: registering,
          builder: (_, value, _) => Welcome(
            motion: motion,
            intro: 'Hi',
            invitation: 'Welcome',
            registering: value,
            busy: false,
            form: const Text('Fixed content'),
          ),
        ),
        compact: compact,
      ));
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('welcome-panel'));
      double top() => tester.getTopLeft(panel).dy;
      final start = top();
      await tester.drag(find.text('Fixed content'), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(top(), start);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(CustomScrollView), findsNothing);
      registering.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final middle = top();
      await tester.pumpAndSettle();
      expect(top(), lessThan(middle));
      expect(middle, lessThan(start));
      registering.value = false;
      await tester.pumpAndSettle();
      expect(top(), closeTo(start, .1));
    });
  }

  testWidgets('Notification follows the welcome panel above the keyboard', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    final motion = WelcomeMotion();
    addTearDown(motion.dispose);
    await tester.pumpWidget(MaterialApp(
      navigatorKey: nav,
      navigatorObservers: [NoticeRoutes.instance],
      home: const Scaffold(),
    ));
    final route = WelcomeRoute((_) => Welcome(
      motion: motion, intro: 'Hi', invitation: 'Start',
      busy: false, form: const Text('Panel'),
    ));
    nav.currentState!.push(route);
    await tester.pumpAndSettle();
    final notices = IntrovertNotificationService(navigatorKey: nav);
    notices.showNotification(message: 'Connection lost', type: NotificationType.error);
    await tester.pumpAndSettle();
    final notice = find.text('Connection lost');
    final panel = find.byKey(route.noticeAnchor);
    double gap() => tester.getTopLeft(panel).dy - tester.getBottomLeft(notice).dy;
    expect(gap(), inInclusiveRange(10, 40));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(gap(), inInclusiveRange(10, 40));
    final anchor = tester.getTopLeft(notice);
    nav.currentState!.pop();
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(notice), anchor);
    notices.dismissCurrentNotification();
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('Password visibility animates and errors move the following action', (tester) async {
    final motion = WelcomeMotion();
    addTearDown(motion.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WelcomeFields(
          motion: motion,
          emailLabel: 'Email',
          passwordLabel: 'Password',
          forgot: 'Reset',
          login: 'Submit',
          invalidEmail: 'Invalid',
          emptyPassword: 'Missing',
          error: null,
          busy: false,
          reset: () {},
          changed: () {},
          submit: (_, _) {},
        ),
      ),
    ));
    final password = find.byType(TextField).last;
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byKey(const ValueKey(true)), findsOneWidget);
    expect(find.byKey(const ValueKey(false)), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    double resetTop() => tester.getTopLeft(find.text('Reset')).dy;
    final initial = resetTop();
    await tester.tap(find.text('Submit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final middle = resetTop();
    await tester.pumpAndSettle();
    expect(middle, greaterThan(initial));
    expect(middle, lessThan(resetTop()));
    expect(tester.getTopLeft(find.text('Invalid')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(TextField).first).dy));
    expect(tester.getBottomLeft(find.text('Invalid')).dy,lessThanOrEqualTo(tester.getTopLeft(password).dy));
    await tester.enterText(find.byType(TextField).first, 'a@example.org');
    await tester.pumpAndSettle();
    expect(find.text('Invalid'), findsNothing);
    expect(resetTop(), closeTo(initial, .1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Registration submits by keyboard or button and blocks repeat taps while busy', (tester) async {
    final shake = AnimationController(vsync: tester);
    addTearDown(shake.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    var submitted = 0;
    Widget form(bool busy) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: FixedAuthLayout(
          child: RegisterForm(
            initialEmail: 'a@example.org',
            isLoading: busy,
            onSubmit: (_, _, password) async {
              expect(password, ' sample-password ');
              submitted++;
            },
            onInputChanged: () {},
            usernameShakeController: shake,
            emailShakeController: shake,
            passwordShakeController: shake,
          ),
        ),
      ),
    );
    await tester.pumpWidget(form(false));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.alternate_email), findsOneWidget);
    expect(VertexIcon.assets[Icons.alternate_email], 'assets/icons/mention.svg');
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'example');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(fields.last.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(fields.last).dy, lessThanOrEqualTo(308));
    await tester.enterText(fields.last, ' sample-password ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(submitted, 1);
    tester.view.resetViewInsets();
    await tester.pumpWidget(form(true));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tester.pumpWidget(form(false));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(submitted, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Search clears once while preserving the trailing action', (tester) async {
    final query = TextEditingController();
    addTearDown(query.dispose);
    final events = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CortexSearchBar(
          controller: query,
          hintText: 'Search',
          onChanged: events.add,
          trailing: const Icon(Icons.tune),
        ),
      ),
    ));
    await tester.enterText(find.byType(TextField), 'model');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(query.text, isEmpty);
    expect(events, ['model', '']);
    expect(find.byIcon(Icons.tune), findsOneWidget);
  });

  testWidgets('Settings rows show a contrasting ripple and respond once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SettingsGroupedRow(
          position: SettingsRowPosition.standalone,
          onTap: () => taps++,
          child: const Text('Support'),
        ),
      ),
    ));
    final well = tester.widget<InkWell>(find.byType(InkWell));
    expect(well.splashFactory, InkRipple.splashFactory);
    expect(well.splashColor!.a, greaterThan(.2));
    await tester.tap(find.text('Support'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  test('Active switch thumb contrasts with the current theme', () {
    for (final theme in ['dark', 'light']) {
      final style = Cortex.themeFor(theme).switchTheme;
      expect(style.thumbColor!.resolve({WidgetState.selected}),
          theme == 'dark' ? Colors.white : Colors.black);
    }
  });
}
