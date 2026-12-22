// Turning on cloud sync asks about chats whose owner is unknown.

import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/settings/data_sync/screen.dart';
import 'package:cortex/settings/providers/general.dart';
import 'package:cortex/sync/controller.dart';
import 'package:cortex/sync/remote.dart';
import 'package:cortex/sync/storage_usage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeSync extends ChangeNotifier implements SyncController {
  _FakeSync(this.unowned);
  final int unowned;
  final List<(bool, bool)> calls = []; // (enabled, includeUnowned)

  @override
  Future<int> unownedChatCount() async => unowned;
  @override
  Future<void> setEnabled(
    bool value, {
    bool keepCloudData = true,
    bool includeUnowned = false,
  }) async => calls.add((value, includeUnowned));

  @override
  Future<void> refreshUsage({bool includeCloud = true}) async {}
  @override
  SyncPhase get phase => SyncPhase.disabled;
  @override
  StorageUsage get localUsage => StorageUsage.empty;
  @override
  RemoteState? get cloudUsage => null;
  @override
  DateTime? get lastSuccessAt => null;
  @override
  String? get lastError => null;
  @override
  int get pendingChanges => 0;
  @override
  bool get isSignedIn => true;
  @override
  bool get isBusy => false;
  @override
  bool get enabled => false;
  @override
  bool get wifiOnly => true;
  @override
  bool get syncChats => true;
  @override
  bool get syncMedia => false;
  @override
  bool get isLoadingUsage => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeSettings extends ChangeNotifier implements SettingsGeneralProvider {
  @override
  bool get isAnonymous => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late AppLocalizations l10n;

  Future<_FakeSync> turnOn(WidgetTester tester, String lang, int unowned) async {
    l10n = await AppLocalizations.delegate.load(Locale(lang));
    final sync = _FakeSync(unowned);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SyncController>.value(value: sync),
        ChangeNotifierProvider<SettingsGeneralProvider>.value(
            value: _FakeSettings()),
      ],
      child: MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const DataSyncScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.dataSyncEnableConfirm));
    await tester.pumpAndSettle();
    return sync;
  }

  testWidgets('including them is passed on', (tester) async {
    final sync = await turnOn(tester, 'tr', 3);
    expect(find.text(l10n.dataSyncUnownedBody(3)), findsOneWidget);
    expect(l10n.dataSyncUnownedBody(3), contains('3 sohbet'));
    expect(sync.calls, isEmpty);
    await tester.tap(find.text(l10n.dataSyncUnownedInclude));
    await tester.pumpAndSettle();
    expect(sync.calls, [(true, true)]);
  });

  testWidgets('leaving them out still turns sync on', (tester) async {
    final sync = await turnOn(tester, 'en', 1);
    expect(find.textContaining('1 chat on this device'), findsOneWidget);
    await tester.tap(find.text(l10n.dataSyncUnownedExclude));
    await tester.pumpAndSettle();
    expect(sync.calls, [(true, false)]);
  });

  testWidgets('cancelling keeps sync off', (tester) async {
    final sync = await turnOn(tester, 'en', 2);
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(sync.calls, isEmpty);
  });

  testWidgets('nothing is asked when every owner is known', (tester) async {
    final sync = await turnOn(tester, 'en', 0);
    expect(find.text(l10n.dataSyncUnownedTitle), findsNothing);
    expect(sync.calls, [(true, false)]);
  });
}
