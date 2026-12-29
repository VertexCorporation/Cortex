import 'package:cortex/loading.dart' show CortexSkeleton, LoadingLayout;
import 'package:cortex/brand/refresh.dart';
import 'package:cortex/glass.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/theme.dart';
import 'package:provider/provider.dart';
import 'package:cortex/fog.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/l10n/app_localizations_en.dart';
import 'package:cortex/chat/services/api.dart';
import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';

import 'api_auth_test.dart' show TestAuth, TestUser;

import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/plugins/model.dart';
import 'package:cortex/plugins/turn.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

part 'plugins/actions.dart';


const gmail = Plugin('gmail', 'Gmail', account: 'acct1');
const action = 'cortex_plugin_action_1';

class PreviewApi extends FakeApi implements PluginPreview {
  @override
  Future<List<Plugin>> preview(String language) async => [gmail];
}

class FakeApi implements PluginApi {
  @override
  bool current = true;
  @override
  String uid = 'u';
  @override
  Stream<bool> session = const Stream.empty();
  int executions = 0;
  bool linked = true, opened = false, fail = false;
  bool losePermissionReply = false;
  String account = 'acct1', permission = 'ask';
  Json? sent;
  final calls = <String>[];
  final waits = <String, Completer<Json>>{};

  @override
  Future<void> open(Uri link) async {
    opened = true;
  }

  @override
  Future<Json> request(
    String endpoint, {
    Json? query,
    Json? body,
    bool Function()? active,
  }) async {
    calls.add(endpoint);
    if (active?.call() == false) throw StateError('inactive');
    final item = {
      'name': 'Gmail',
      'slug': 'gmail',
      'connected': linked,
      'connectedAccountId': account,
      'permission': permission,
      'description': 'Read and send email',
      'toolsCount': 7,
    };
    final tool = {
      'name': 'Send email',
      'slug': 'GMAIL_SEND_EMAIL',
      'toolkitSlug': 'gmail',
      'connectedAccountId': account,
      'permission': permission,
      'version': '1',
      'readOnly': false,
      'inputParameters': {
        'type': 'object',
        'properties': {
          'to': {'type': 'string'},
          'body': {'type': 'string'},
        },
        'required': ['to'],
        'additionalProperties': false,
      },
    };
    switch (endpoint) {
      case 'getIntegrations':
        final wait = waits[query?['search']];
        if (wait != null) return wait.future;
        return {
          'installed': [if (linked) item],
          'items': [item],
        };
      case 'startIntegrationConnection':
        return {
          'connectedAccountId': 'acct1',
          'redirectUrl': 'https://example.com/auth',
        };
      case 'setIntegrationPermission':
        permission = body!['permission'];
        if (losePermissionReply) throw TimeoutException('Response lost');
        return {'toolkitSlug': 'gmail', 'permission': permission};
      case 'disconnectIntegration':
        linked = false;
        return {};
      case 'discoverIntegrationTools':
        final discovery = waits[endpoint];
        if (discovery != null) await discovery.future;
        return {
          'tools': [
            {...tool, 'toolkitSlug': 'other'},
            tool,
          ],
        };
      case 'getIntegrationTool':
        return linked
            ? {'tool': tool}
            : {'code': 'integration_connection_required'};
      case 'executeIntegrationTool':
        executions++;
        sent = body;
        if (fail) throw TimeoutException('timeout');
        return {
          'success': true,
          'data': {'id': 42},
        };
      default:
        throw UnsupportedError(endpoint);
    }
  }
}

TextEditingValue value(String text, [int? cursor]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor ?? text.length),
);

Future<PluginTurn> discover(
  FakeApi api, {
  PluginApproval? approve,
  Plugin plugin = gmail,
}) async {
  final turn = PluginTurn(
    api,
    [plugin],
    () => api.current,
    approve ?? (_, _, _, _) async => true,
  );
  expect(turn.definitions.length, 1);
  await turn.call(PluginTurn.discover, '{"query":"send","app":"gmail"}');
  return turn;
}

Widget host(Widget child) => ChangeNotifierProvider(
  create: (_) => ThemeProvider('dark'),
  child: MaterialApp(
    scrollBehavior: const CortexScrollBehavior(),
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  testWidgets('plugin loading rows have equal top and bottom insets', (tester) async {
    for (final height in [176.0, 162.0, 110.0, 68.0]) {
      await tester.pumpWidget(host(Center(child: SizedBox(
        width: 250,
        height: height,
        child: const CortexSkeleton(LoadingLayout.picker),
      ))));
      final picker = find.byType(CortexSkeleton);
      final rows = find.descendant(of: picker, matching: find.byType(Row));
      final panel = tester.getRect(picker);
      final top = tester.getTopLeft(rows.first).dy - panel.top;
      final bottom = panel.bottom - tester.getBottomLeft(rows.last).dy;
      expect(top, closeTo(bottom, .01));
      expect(top, greaterThanOrEqualTo(8));
      if (height == 176) expect(top, 24);
      if (height >= 162) expect(rows, findsNWidgets(3));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('pull to refresh stays below the app bar and retracts once', (tester) async {
    var calls = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(host(Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: CortexRefresh(
        onRefresh: () {
          calls++;
          return pending.future;
        },
        child: ListView(physics: const AlwaysScrollableScrollPhysics()),
      ),
    )));
    final glass = find.descendant(
      of: find.byType(CortexRefresh), matching: find.byType(GlassClip),
    );
    expect(glass, findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 250));
    expect(calls, 1);
    expect(tester.getTopLeft(glass).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy));
    pending.complete();
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(calls, 1);
  });

  testWidgets('selected app keeps one editable slot for the icon and joins suffixes', (tester) async {
    final draft = PluginDraft()..select('u', gmail);
    final controller = PluginTextController(draft, icon: (_) => const Icon(Icons.mail_outline));
    controller.value = value('💬 @Gmail ');
    await tester.pumpWidget(host(Scaffold(body: TextField(controller: controller))));
    controller.value = value("💬 @Gmail '");
    expect(controller.text, "💬 @Gmail'");
    controller.value = value("💬 @Gmail'den");
    await tester.pump();
    expect(find.byIcon(Icons.mail_outline), findsOneWidget);
    final span = controller.buildTextSpan(context: tester.element(find.byType(TextField)),
        style: null, withComposing: true);
    expect(span.toPlainText().length, controller.text.length);
    expect(span.toPlainText(), isNot(contains('@')));
    expect((span.children![2] as TextSpan).style!.fontWeight, FontWeight.bold);
    final before = tester.getRect(find.byIcon(Icons.mail_outline));
    controller.value = controller.value.copyWith(
      composing: TextRange(start: 3, end: controller.text.length),
    );
    await tester.pump();
    expect(tester.getRect(find.byIcon(Icons.mail_outline)), before);
    expect(controller.buildTextSpan(context: tester.element(find.byType(TextField)),
        style: null, withComposing: true).toPlainText().length, controller.text.length);
    for (final suffix in ["'den", '’de', 'ʼi']) {
      expect(draft.snapshot('u', '@Gmail$suffix'), [gmail]);
    }
    expect(draft.snapshot('u', '@GmailXYZ'), isEmpty);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('slow App Check still allows initial tool discovery', (tester) async {
    final api = FakeApi();
    final pending = Completer<Json>();
    api.waits['discoverIntegrationTools'] = pending;
    final turn = PluginTurn(api, [gmail], () => true, (_, _, _, _) async => false);
    final prepared = turn.prepare();
    await tester.pump(const Duration(seconds: 5));
    pending.complete({});
    await tester.pump();
    await prepared;
    expect(turn.definitions.last['function']['name'], action);
    expect(api.calls, ['discoverIntegrationTools']);
    expect(api.executions, 0);
  });

  test('two selected sends discover independently and deduplicate only within a turn', () async {
    final api = FakeApi();
    final ids = <String>{};
    final draft = PluginDraft();
    var approvals = 0;
    for (var i = 0; i < 2; i++) {
      expect(draft.snapshot('u', '@Gmail’den'), isEmpty);
      draft.select('u', gmail);
      final turn = PluginTurn(api, draft.snapshot('u', '@Gmail’den'), () => true,
          (_, _, _, _) async { approvals++; return true; });
      draft.clear();
      await Future.wait([turn.prepare(), turn.prepare()]);
      expect(turn.definitions.last['function']['name'], action);
      expect(api.executions, 2 * i);
      for (final recipient in ['one', 'one', 'two']) {
        final output = await turn.call(action, jsonEncode({'to': recipient}));
        expect(jsonDecode(output)['success'], true);
      }
      ids.add(api.sent!['turnId'] as String);
    }
    expect(ids.length, 2);
    expect(api.calls.where((c) => c == 'discoverIntegrationTools'), hasLength(2));
    expect(approvals, 4);
    expect(api.executions, 4);
  });

  testWidgets('plugin failure stays grouped above search and retry recovers', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    final pending = api.waits[''] = Completer<Json>();
    await tester.pumpWidget(host(PluginPage(api: api)));
    await tester.pump();
    final viewport = find.byType(CustomScrollView);
    final search = find.byType(TextField);
    expect(find.byKey(const ValueKey('plugin-skeleton-0')), findsOneWidget);
    expect(tester.getBottomLeft(viewport).dy, closeTo(844, 1));
    expect(tester.getBottomLeft(search).dy, lessThan(tester.getBottomLeft(viewport).dy));
    expect(844 - tester.getBottomLeft(search).dy, closeTo(16, 3));
    pending.completeError(TimeoutException('network'));
    await tester.pumpAndSettle();
    final group = find.byKey(const ValueKey('plugin-empty'));
    final error = find.text(AppLocalizationsEn().pluginsError);
    final retry = find.text(AppLocalizationsEn().retry);
    expect(find.descendant(of: group, matching: error), findsOneWidget);
    expect(find.descendant(of: group, matching: retry), findsOneWidget);
    expect(tester.getSize(group).height, lessThan(220));
    expect(tester.getCenter(group).dx, closeTo(195, 1));
    expect(tester.getCenter(group).dy, closeTo(422, 60));
    expect(tester.getTopLeft(retry).dy, greaterThan(tester.getBottomLeft(error).dy));
    api.waits.clear();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Gmail'), findsOneWidget);
    expect(api.calls, hasLength(2));
  });

  test('disk preview is locked until fresh account verification', () async {
    final api = PreviewApi();
    final catalog = PluginCatalog(api, 'tr');
    final pending = api.waits[''] = Completer<Json>();
    final load = catalog.load();
    await Future<void>.delayed(Duration.zero);
    expect(catalog.items['gmail']!.connected, isFalse);
    expect(catalog.accountsUnavailable, isTrue);
    expect(catalog.installed, isEmpty);
    pending.complete({'items': [{'name':'Gmail', 'slug':'gmail'}], 'installed': []});
    await load;
    expect(catalog.accountsUnavailable, isFalse);
    catalog.dispose();
  });

  test('partial refresh recovers accounts without another catalog read', () async {
    final api = PreviewApi();
    final catalog = PluginCatalog(api, 'tr');
    api.waits[''] = Completer<Json>()..complete({
      'items': [{'slug':'gmail', 'name':'Gmail'}],
      'accountsUnavailable': true,
    });
    await catalog.load();
    await Future<void>.delayed(Duration.zero);
    expect(catalog.installed['gmail']?.account, 'acct1');
    expect(catalog.accountsUnavailable, isFalse);
    expect(catalog.failed, isFalse);
    expect(api.calls, hasLength(2));
    catalog.dispose();
  });

  test('partial catalog is usable for display only and retry fetches accounts', () async {
    final api = FakeApi();
    final catalog = PluginCatalog(api, 'tr');
    api.waits[''] = Completer<Json>()..complete({
      'items': [{'slug': 'gmail', 'name': 'Gmail'}],
      'accountsUnavailable': true,
    });
    await catalog.load();
    expect(catalog.items.keys, ['gmail']);
    expect(catalog.accountsUnavailable, isTrue);
    expect(catalog.installed, isEmpty);
    expect(catalog.failed, isTrue);
    api.waits.clear();
    await catalog.load(query: '');
    expect(catalog.failed, isFalse);
    expect(catalog.accountsUnavailable, isFalse);
    expect(catalog.installed['gmail']?.account, 'acct1');
    expect(api.calls, hasLength(2));
    catalog.dispose();
  });

  test('empty default catalog is retryable but empty searches are valid', () async {
    final api = FakeApi();
    final catalog = PluginCatalog(api, 'en');
    api.waits[''] = api.waits['none'] = Completer<Json>()..complete({
      'installed': [], 'items': [],
    });
    await catalog.load();
    expect(catalog.failed, isTrue);
    await catalog.load(query: 'none');
    expect(catalog.failed, isFalse);
    expect(catalog.items, isEmpty);
    catalog.dispose();
  });

  test(
    'slow artwork does not block a page and filters reuse cached results',
    () async {
      final api = FakeApi();
      final images = Completer<void>();
      final catalog = PluginCatalog(api, 'tr', prepare: (_) => images.future);
      await catalog.load().timeout(const Duration(seconds: 1));
      expect(catalog.items.keys, ['gmail']);
      await catalog.load(filter: 'work');
      final count = api.calls.length;
      await catalog.load(filter: '');
      expect(api.calls.length, count);
      expect(catalog.loading, false);
      expect(catalog.items.keys, ['gmail']);
      images.complete();
      catalog.dispose();
    },
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('mentions preserve suffixes, caret and non-ASCII text, skip addresses and selections', () {
    expect(PluginMention.at(value('test@gmail')), isNull);
    expect(PluginMention.at(value('ayşe@')), isNull);
    expect(PluginMention.at(value('@@x')), isNull);
    expect(PluginMention.at(value('@')), isNotNull);
    final text = '💬 @gma eski';
    final mention = PluginMention.at(value(text, 5))!;
    expect(mention.query, 'g');
    expect(mention.insert(text, 'gmail'), value('💬 @gmail eski', 10));
    expect(
      PluginMention.at(
        value('@gm').copyWith(
          selection: const TextSelection(baseOffset: 0, extentOffset: 2),
        ),
      ),
      isNull,
    );
  });
  test(
    'only explicit selections survive until the mention or account changes',
    () {
      final draft = PluginDraft();
      expect(draft.snapshot('u', '@gmail '), isEmpty);
      draft.select('u', gmail);
      expect(draft.snapshot('u', '@gmail hello'), [gmail]);
      expect(draft.snapshot('another', '@gmail'), isEmpty);
      draft.retain('@gmailx');
      expect(draft.snapshot('u', '@gmail'), isEmpty);
    },
  );
  test(
    'a repeated picker open coalesces in-flight reads and reuses results',
    () async {
      final api = FakeApi();
      final catalog = PluginCatalog(api, 'tr');
      api.waits[''] = Completer<Json>();
      final first = catalog.load(query: '');
      await catalog.load(query: '');
      api.waits['']!.complete({
        'installed': [],
        'items': [
          {'slug': 'gmail', 'name': 'Gmail'},
        ],
      });
      await first;
      await catalog.load(query: '');
      expect(api.calls.length, 1);
      expect(catalog.items['gmail']?.name, 'Gmail');
      catalog.dispose();
    },
  );

  test('multiword mention has an exact range and no pasted authorization', () {
    final draft = PluginDraft();
    const app = Plugin('google_calendar', 'Google Calendar', account: 'test');
    const text = 'Use @Google Calendar now';
    expect(draft.snapshot('u', text), isEmpty);
    draft.select('u', app);
    expect(draft.snapshot('u', text), [app]);
    final span = pluginSpan(text, draft.displayNames, null);
    expect(span.toPlainText(), text);
    expect(span.children![1].toPlainText(), '@Google Calendar');
    expect(draft.snapshot('u', '@Google Calendarx'), isEmpty);
  });

  test('stale search never overwrites a newer page', () async {
    final api = FakeApi();
    api.waits['old'] = Completer<Json>();
    final catalog = PluginCatalog(api, 'tr');
    final old = catalog.load(query: 'old');
    await catalog.load(query: 'new');
    api.waits['old']!.complete({'installed': [], 'items': []});
    await old;
    expect(catalog.installed.keys, ['gmail']);
    expect(catalog.items.keys, ['gmail']);
    catalog.dispose();
  });
  _registerActions();

}
