import 'dart:typed_data';

import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/advanced/keys.dart';
import 'package:cortex/settings/advanced/screen.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _secret = 'sk-or-v1-0123456789abcdef4f2a';
const _accountId = '0123456789abcdef0123456789abcdef';

class _Provider implements HttpClientAdapter {
  int status = 200;
  bool offline = false;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return ResponseBody.fromString('{}', status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Provider provider;
  late ApiKeys keys;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    provider = _Provider();
    keys = ApiKeys(dio: Dio()..httpClientAdapter = provider);
  });

  test('the section ships switched off', () {
    expect(advancedSettingsEnabled, isFalse);
  });

  test('malformed input never becomes a key', () {
    const router = KeyProvider.openRouter;
    const cloud = KeyProvider.cloudflare;
    expect(ApiKey.parse(router, '  $_secret\n', '')?.secret, _secret);
    for (final bad in ['', 'short', '$_secret\r\nX-Evil: 1', '$_secret ş']) {
      expect(ApiKey.parse(router, bad, ''), isNull, reason: bad);
    }
    expect(ApiKey.parse(cloud, _secret, _accountId)?.account, _accountId);
    for (final bad in ['', '../user', '${_accountId}0']) {
      expect(ApiKey.parse(cloud, _secret, bad), isNull, reason: bad);
    }
    expect('${const ApiKey(_secret)}', isNot(contains(_secret)));
  });

  test('keys are separate per account and provider', () async {
    const cloud = ApiKey(_secret, account: _accountId);
    await keys.save('alice', KeyProvider.openRouter, const ApiKey(_secret));
    await keys.save('alice', KeyProvider.cloudflare, cloud);
    await keys.save('bob', KeyProvider.openRouter, const ApiKey('b$_secret'));
    expect(
      (await keys.read('alice', KeyProvider.cloudflare))?.account,
      _accountId,
    );
    await keys.removeAll('alice');
    for (final p in KeyProvider.values) {
      expect(await keys.read('alice', p), isNull);
    }
    expect(
      (await keys.read('bob', KeyProvider.openRouter))?.secret,
      'b$_secret',
    );
  });

  test('a key is sent only to its own provider', () async {
    await keys.check(KeyProvider.openRouter, const ApiKey(_secret));
    await keys.check(
      KeyProvider.cloudflare,
      const ApiKey(_secret, account: _accountId),
    );
    expect(provider.requests.map((r) => '${r.method} ${r.uri}'), [
      'GET https://openrouter.ai/api/v1/key',
      'GET https://api.cloudflare.com/client/v4/accounts/$_accountId'
          '/ai/models/search?per_page=1',
    ]);
    for (final request in provider.requests) {
      expect(request.headers['Authorization'], 'Bearer $_secret');
      expect(request.followRedirects, isFalse);
    }
  });

  test('provider answers map to a clear result', () async {
    Future<KeyCheck> check(KeyProvider p, int status) {
      provider.status = status;
      return keys.check(p, const ApiKey(_secret, account: _accountId));
    }

    const router = KeyProvider.openRouter;
    const cloud = KeyProvider.cloudflare;
    expect(await check(router, 200), KeyCheck.works);
    expect(await check(router, 401), KeyCheck.rejected);
    expect(await check(router, 404), KeyCheck.unavailable);
    expect(await check(cloud, 400), KeyCheck.rejected);
    expect(await check(cloud, 404), KeyCheck.rejected);
    for (final status in [302, 429, 500]) {
      expect(await check(router, status), KeyCheck.unavailable);
    }
    provider.offline = true;
    expect(await check(router, 200), KeyCheck.unavailable);
  });

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    bool Function()? isCurrent,
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(locale),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ApiKeysPanel(
              uid: 'alice',
              isCurrent: isCurrent ?? () => true,
              keys: keys,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester) async {
    await tester.tap(find.text('OpenRouter'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), _secret);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check and save'));
    await tester.pumpAndSettle();
  }

  testWidgets('a key is checked, saved, masked and removed', (tester) async {
    await open(tester);
    expect(find.text('Add key'), findsNWidgets(2));
    await enter(tester);
    expect(find.text('•••• 4f2a'), findsOneWidget);
    expect(find.textContaining(_secret), findsNothing);
    expect(
      (await keys.read('alice', KeyProvider.openRouter))?.secret,
      _secret,
    );

    await tester.tap(find.text('OpenRouter'));
    await tester.pumpAndSettle();
    expect(find.text('•••• 4f2a · Working'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this key?'), findsOneWidget);
    await tester.tap(find.widgetWithText(PanelButton, 'Remove').last);
    await tester.pumpAndSettle();
    expect(find.text('Add key'), findsNWidgets(2));
    expect(await keys.read('alice', KeyProvider.openRouter), isNull);
  });

  testWidgets('a rejected or unchecked key is not saved', (tester) async {
    provider.status = 401;
    await open(tester);
    await enter(tester);
    expect(find.text('The provider did not accept this key.'), findsOneWidget);
    provider.offline = true;
    await tester.tap(find.text('Check and save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not check the key. Try again later.'),
      findsOneWidget,
    );
    expect(await keys.read('alice', KeyProvider.openRouter), isNull);
  });

  testWidgets('switching accounts cancels the save', (tester) async {
    await open(tester, isCurrent: () => false);
    await enter(tester);
    expect(await keys.read('alice', KeyProvider.openRouter), isNull);
  });

  testWidgets('it fits a small screen with large text in all languages', (
    tester,
  ) async {
    await keys.save(
      'alice',
      KeyProvider.cloudflare,
      const ApiKey(_secret, account: _accountId),
    );
    for (final locale in AppLocalizations.supportedLocales) {
      await open(tester, locale: locale, scale: 1.6);
      await tester.tap(find.text('Cloudflare'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });
}
