part of '../plugins_test.dart';

void _registerActions() {
  test('plain web queries allow native grounding and keep file tools when scoped', () async {
    final auth = TestAuth()..user = TestUser('u', (_) async => 'token');
    final dio = _attestedTestDio();
    addTearDown(() => dio.close(force: true));
    late Json request;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      request = jsonDecode(options.data);
      handler.resolve(Response(requestOptions: options, data: ResponseBody.fromString(
        'event: done\ndata: {"truncated":false}\n\n', 200)));
    }));
    for (final query in ['search', 'search document_scope']) {
      await ApiService(auth: auth, dio: dio).getOnlineModelResponse(
        modelId: 'cortex/auto', userInput: query, context: [],
        localizations: AppLocalizationsEn(), langCode: 'en', enableWebSearch: true,
      );
      expect(request['enableWebSearch'], isTrue);
      expect(request.containsKey('tools'), query.contains('document_scope'));
      expect(request.containsKey('tool_choice'), query.contains('document_scope'));
    }
  });

  test('complete simultaneous plugin calls retain IDs and object arguments', () async {
    final client = FakeApi();
    final turn = await discover(client);
    expect(turn.routingHint, contains('gmail'));
    expect(turn.routingHint, isNot(contains(gmail.account!)));
    final auth = TestAuth()..user = TestUser('u', (_) async => 'token');
    final dio = _attestedTestDio();
    addTearDown(() => dio.close(force: true));
    final batch = [
      for (final id in ['a', 'b'])
        {'id': id, 'function': {'name': action, 'arguments': {'to': id}}},
    ];
    final events = 'event: web_search_started\ndata: {"active":true}\n\n'
        'event: citations\ndata: {"citations":[{"url":"https://example.org/"}]}\n\n'
        'event: tool_calls\ndata: ${jsonEncode(batch)}\n\n'
        'event: done\ndata: {"truncated":false}\n\n';
    final activity = <bool>[];
    List<dynamic>? citations;
    late Json request;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      request = jsonDecode(options.data);
      handler.resolve(Response(requestOptions: options,
          data: ResponseBody.fromString(events, 200)));
    }));
    List<dynamic>? result;
    await ApiService(auth: auth, dio: dio).getOnlineModelResponse(
      modelId: 'cortex/auto', userInput: '@gmail', context: [],
      localizations: AppLocalizationsEn(), langCode: 'en',
      enableWebSearch: true,
      onWebSearchActive: activity.add,
      onCitations: (sources) { citations = sources; },
      pluginTools: turn.definitions, onToolCall: (calls) { result = calls; },
    );
    expect(request['enableWebSearch'], isTrue);
    final names = (request['tools'] as List).map((t) => t['function']['name']);
    expect(names, containsAll([action, 'calculate', PluginTurn.discover]));
    expect(activity, containsAllInOrder([true, false]));
    expect(citations!.single['url'], 'https://example.org/');
    expect(result!.map((c) => c['id']), ['a', 'b']);
    expect(jsonDecode(result!.last['function']['arguments']), {'to': 'b'});
    expect(client.executions, 0);
  });

  test('one app, validated arguments, approval and a single write across reordered retries', () async {
    final api = FakeApi();
    var prompts = 0;
    final turn = await discover(
      api,
      approve: (_, _, _, _) async {
        prompts++;
        return true;
      },
    );
    expect(turn.definitions.length, 2);
    await turn.call(PluginTurn.discover, '{"query":"read","app":"other"}');
    expect(api.calls.length, 1);
    for (final raw in ['{}', '{"to":3}', '{"to":"x","confirmed":true}', '{']) {
      await turn.call(action, raw);
    }
    expect(prompts, 0);
    final results = await Future.wait([
      turn.call(action, '{"to":"x","body":"b"}'),
      turn.call(action, '{"body":"b","to":"x"}'),
    ]);
    expect(jsonDecode(results.first)['data']['id'], 42);
    expect(results.first, results.last);
    expect(prompts, 1);
    expect(api.executions, 1);
    expect(api.sent!['confirmed'], true);
    expect(api.sent!['turnId'], turn.id);
    expect(api.sent!['connectedAccountId'], 'acct1');
  });
  for (final reason in [
    'decline',
    'sign-out',
    'switch',
    'disconnect',
    'permission',
    'stop',
  ]) {
    test('no execution after $reason', () async {
      final api = FakeApi();
      final turn = await discover(
        api,
        approve: (_, _, _, _) async {
          if (reason == 'stop') api.current = false;
          return reason != 'decline';
        },
      );
      if (reason == 'sign-out') api.current = false;
      if (reason == 'switch') api.account = 'acct2';
      if (reason == 'disconnect') api.linked = false;
      if (reason == 'permission') api.permission = 'allow';
      await turn.call(action, '{"to":"x"}');
      expect(api.executions, 0);
    });
  }
  test('timeout blocks repeat calls even with changed arguments', () async {
    final api = FakeApi()..fail = true;
    final turn = await discover(api);
    await turn.call(action, '{"to":"x"}');
    await turn.call(action, '{"to":"y"}');
    expect(api.executions, 1);
  });
  test('read-only and off never expose a write', () async {
    final api = FakeApi()..permission = 'read_only';
    final turn = await discover(
      api,
      plugin: const Plugin(
        'gmail',
        'Gmail',
        account: 'acct1',
        permission: 'read_only',
      ),
    );
    expect(turn.definitions.length, 1);
    expect(
      PluginTurn(
        api,
        [const Plugin('gmail', 'Gmail', account: 'acct1', permission: 'off')],
        () => true,
        (_, _, _, _) async => true,
      ).definitions,
      isEmpty,
    );
  });
  testWidgets('picker expands above the composer and inserts a bound mention', (
    tester,
  ) async {
    final api = FakeApi();
    final controller = TextEditingController();
    final focus = FocusNode();
    final draft = PluginDraft();
    await tester.pumpWidget(
      host(
        Scaffold(
          body: Column(
            children: [
              const Spacer(),
              PluginPicker(
                controller: controller,
                focus: focus,
                draft: draft,
                enabled: true,
                api: api,
              ),
              TextField(controller: controller, focusNode: focus),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'hi x@foo');
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);
    final before = tester.getRect(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'gmailime erişebilir misin');
    await tester.pumpAndSettle();
    expect(draft.snapshot('u', controller.text), isEmpty);
    expect(find.text('Gmail'), findsNothing);
    expect(api.calls, isEmpty);
    controller.clear();
    draft.clear();
    await tester.enterText(find.byType(TextField), 'hi @');
    await tester.pumpAndSettle();
    final initialCalls = api.calls.length;
    await tester.enterText(find.byType(TextField), 'hi @gmai');
    await tester.pumpAndSettle();
    expect(find.text('Gmail'), findsOneWidget);
    expect(find.text(AppLocalizationsEn().pluginsMore), findsNothing);
    await tester.enterText(find.byType(TextField), 'hi @Gma');
    await tester.pumpAndSettle();
    expect(find.text('Gmail'), findsOneWidget);
    expect(api.calls.length, initialCalls);
    await tester.enterText(find.byType(TextField), 'hi @gm');
    await tester.pumpAndSettle();
    expect(find.text('Gmail'), findsOneWidget);
    expect(tester.getRect(find.byType(TextField)), before);
    expect(tester.getBottomLeft(find.text('Gmail')).dy, lessThan(before.top));
    await tester.tap(find.text('Gmail'));
    await tester.pumpAndSettle();
    expect(controller.text, 'hi @Gmail ');
    expect(draft.snapshot('u', controller.text).single.account, 'acct1');
    controller.clear();
    draft.clear();
    await tester.enterText(find.byType(TextField), '@gm');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gmail'));
    await tester.pumpAndSettle();
    expect(draft.snapshot('u', controller.text).single.account, 'acct1');
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    focus.dispose();
  });
  testWidgets(
    'connection must match the expected account before showing success',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = FakeApi()..linked = false;
      await tester.pumpWidget(host(PluginPage(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connect'));
      await tester.pump();
      expect(api.opened, true);
      api
        ..linked = true
        ..account = 'other';
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Connected'), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      api.account = 'acct1';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(
        find.text('Connected'),
        findsOneWidget,
        reason:
            '${api.calls} ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data)}',
      );
      await tester.tap(find.text('Read only'));
      await tester.pumpAndSettle();
      expect(api.permission, 'read_only');
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(api.linked, true);
      await tester.tap(find.text('Disconnect').last);
      await tester.pumpAndSettle();
      expect(api.linked, false);
    },
  );
  testWidgets('lost permission response reconciles once without replaying the write', (tester) async {
    final api = FakeApi()..losePermissionReply = true;
    await tester.pumpWidget(host(PluginPage(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gmail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read only'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpAndSettle();
    expect(api.permission, 'read_only');
    expect(api.calls.where((c) => c == 'setIntegrationPermission'), hasLength(1));
    expect(api.calls.last, 'getIntegrations');
    expect(find.text(AppLocalizationsEn().pluginsFailed), findsNothing);
  });

  testWidgets('a dismissed preview does not grant permission', (tester) async {
    late BuildContext parent;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (ctx) {
            parent = ctx;
            return const Scaffold();
          },
        ),
      ),
    );
    final approval = confirmPluginAction(
      parent,
      gmail,
      {'name': 'Send email', 'slug': 'GMAIL_SEND_EMAIL'},
      {'to': 'person@example.com'},
      () => true,
    );
    await tester.pumpAndSettle();
    expect(find.text('Send email'), findsOneWidget);
    expect(find.textContaining('person@example.com'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await approval, false);
  });

  testWidgets(
    'cancel stops polling, retry starts a fresh connection and times out',
    (tester) async {
      final api = FakeApi()..linked = false;
      await tester.pumpWidget(host(PluginPage(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connect'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      final count = api.calls.length;
      await tester.pump(const Duration(seconds: 8));
      expect(api.calls.length, count);
      await tester.tap(find.text('Connect'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 181));
      await tester.pumpAndSettle();
      expect(find.text('Connection timed out.'), findsOneWidget);
      expect(
        api.calls.where((name) => name == 'startIntegrationConnection').length,
        2,
      );
    },
  );
  test('approval suspends execution, then resumes exactly once', () async {
    final api = FakeApi();
    final decision = Completer<bool>();
    final requested = Completer<void>();
    final turn = await discover(api, approve: (_, _, _, _) {
      requested.complete();
      return decision.future;
    });
    final stages = <bool>[];
    turn.onApproval = (name, waiting) => stages.add(waiting);
    final result = turn.call(action, '{"to":"test@example.org"}');
    await requested.future;
    expect(stages, [true]);
    expect(api.executions, 0);
    decision.complete(true);
    await result;
    expect(stages, [true, false]);
    expect(api.executions, 1);
  });

  test('incomplete or unoffered SSE batches never reach the dispatcher', () async {
    final auth = TestAuth()..user = TestUser('u', (_) async => 'token');
    final dio = _attestedTestDio();
    addTearDown(() => dio.close(force: true));
    final api = ApiService(auth: auth, dio: dio);
    const done = 'event: done\ndata: {"truncated":false}\n\n';
    const batch = 'event: tool_calls\ndata: [{"index":0,"id":"a","function":{"name":"calculate","arguments":"{}"}}]\n\n';
    var events = '';
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(Response(requestOptions: options, data: ResponseBody.fromString(events, 200)));
    }));
    for (final input in [
      batch,
      batch + done.replaceAll('false', 'true'),
      batch + batch.replaceAll('index":0', 'index":1') + done,
      batch.replaceAll('calculate', action) + done,
      '${batch}event: tool_calls\ndata: [\n\n$done',
    ]) {
      events = input;
      var interrupted = false;
      var dispatched = false;
      await api.getOnlineModelResponse(
        modelId: 'cortex/auto', userInput: 'calculate', context: [],
        localizations: AppLocalizationsEn(), langCode: 'en',
        onToolCall: (_) { dispatched = true; },
        onStreamDone: (value) { interrupted = value; },
      );
      expect(interrupted, isTrue);
      expect(dispatched, isFalse);
    }
  });

  test('real SSE parser carries turn-only discovery, schemas and split calls', () async {
    final client = FakeApi();
    final turn = PluginTurn(
      client,
      [gmail],
      () => true,
      (_, _, _, _) async => true,
    );
    final auth = TestAuth()..user = TestUser('u', (_) async => 'token');
    final dio = _attestedTestDio();
    addTearDown(() => dio.close(force: true));
    final bodies = <Json>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          bodies.add(jsonDecode(options.data));
          final name = bodies.length == 1 ? PluginTurn.discover : action;
          final raw = bodies.length == 1
              ? '{"app":"gmail","query":"send"}'
              : '{"to":"test@example.org"}';
          final events = StringBuffer();
          for (final (index, piece) in [
            raw.substring(0, 5),
            raw.substring(5),
          ].indexed) {
            events.writeln('event: tool_calls');
            events.writeln(
              'data: ${jsonEncode([
                {
                  'index': 0,
                  if (index == 0) 'id': 'call_1',
                  'function': {if (index == 0) 'name': name, 'arguments': piece},
                },
              ])}',
            );
            events.writeln();
          }
          events.write('event: done\ndata: {"truncated":false}\n\n');
          handler.resolve(
            Response(
              requestOptions: options,
              data: ResponseBody.fromString(events.toString(), 200),
            ),
          );
        },
      ),
    );
    final api = ApiService(auth: auth, dio: dio);
    for (var i = 0; i < 3; i++) {
      List<dynamic>? calls;
      var interrupted = true;
      await api.getOnlineModelResponse(
        modelId: 'cortex/auto',
        userInput: '@gmail send',
        context: [],
        localizations: AppLocalizationsEn(),
        langCode: 'en',
        pluginTools: i == 2 ? [] : turn.definitions,
        onToolCall: (items) {
          calls = items;
        },
        onStreamDone: (value) {
          interrupted = value;
        },
      );
      expect(interrupted, i == 2);
      if (i == 2) expect(calls, isNull);
      final offered = (bodies.last['tools'] as List).map(
        (t) => t['function']['name'],
      );
      expect(offered.contains(PluginTurn.discover), i != 2);
      expect(offered.contains(action), i == 1);
      if (i < 2) {
        final fn = calls!.single['function'];
        await turn.call(fn['name'], fn['arguments']);
      }
    }
    expect(client.executions, 1);
  });
}


// Plugin tests intercept requests locally and have no native Firebase app.
Dio _attestedTestDio() => Dio()
  ..interceptors.add(FulcrumAppCheckInterceptor(
    readToken: () async => 'fixture-attestation',
    refreshToken: () async => 'renewed-fixture-attestation',
  ));
