import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/library/utils.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/plugins/model.dart';

import 'plugins_test.dart' show FakeApi, host;

import 'dart:io';
import 'dart:typed_data';

import 'package:cortex/search_results.dart';
import 'package:cortex/library/backend/data/user.dart';
import 'package:cortex/library/backend/utils.dart';
import 'package:cortex/library/backend/system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a generic logo and a smaller variant without a usable URL do not hide downloads', () {
    final model = ModelEntity.fromMap({
      'id': 'new-family',
      'type': 'offline',
      'imagePath': 'assets/icons/self.svg',
      'variants': {
        'missing': {'id': 'missing', 'size': 310, 'ram': 500},
        'valid': {
          'id': 'valid',
          'size': 900,
          'ram': 2200,
          'url': 'https://huggingface.co/a/b/resolve/main/m.gguf',
        },
      },
    }, 'en');
    final family = ModelService.normalizeOfflineModelForCatalog(
      model,
      minOfflineSizeMb: 1,
      maxOfflineRamMb: 32000,
      maxOfflineSizeMb: 1048576,
    );
    expect(family, isNotNull);
    expect(ModelDataUtils.getOptimalVariantId(family!), 'valid');
    expect(ModelDataUtils.getOptimalDownloadUrl(family), endsWith('m.gguf'));
  });
  testWidgets('plus menu browsing leaves text untouched until selection', (
    tester,
  ) async {
    final api = FakeApi();
    final input = TextEditingController(text: 'Keep me');
    final focus = FocusNode();
    final draft = PluginDraft();
    final key = GlobalKey<PluginPickerState>();
    await tester.pumpWidget(
      host(
        Scaffold(
          body: Column(
            children: [
              PluginPicker(
                key: key,
                controller: input,
                focus: focus,
                draft: draft,
                enabled: true,
                api: api,
              ),
              TextField(controller: input, focusNode: focus),
            ],
          ),
        ),
      ),
    );
    key.currentState!.browse();
    await tester.pumpAndSettle();
    expect(input.text, 'Keep me');
    await tester.tap(find.text('Gmail'));
    await tester.pumpAndSettle();
    expect(input.text, 'Keep me @gmail ');
    expect(find.byType(InputChip), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    input.dispose();
    focus.dispose();
  });
  testWidgets(
    'OAuth binds the verified account to this draft, and removal revokes it',
    (tester) async {
      final api = FakeApi()..linked = false;
      final input = TextEditingController();
      final focus = FocusNode();
      final draft = PluginDraft();
      await tester.pumpWidget(
        host(
          Scaffold(
            body: Column(
              children: [
                PluginPicker(
                  controller: input,
                  focus: focus,
                  draft: draft,
                  enabled: true,
                  api: api,
                ),
                TextField(controller: input, focusNode: focus),
              ],
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Draft @gm');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gmail'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connect'));
      await tester.pump();
      expect(api.opened, isTrue);
      expect(input.text, 'Draft @gm');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      api.linked = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(input.text, 'Draft @gmail ');
      expect(draft.snapshot('u', input.text).single.account, 'acct1');
      expect(focus.hasFocus, isTrue);
      tester.widget<InputChip>(find.byType(InputChip)).onDeleted!();
      await tester.pump();
      expect(draft.snapshot('u', input.text), isEmpty);
      expect(find.byType(InputChip), findsNothing);
      await tester.pumpWidget(const SizedBox());
      input.dispose();
      focus.dispose();
    },
  );

  testWidgets('rapid replacements keep one viewport, caret and focus', (
    tester,
  ) async {
    final input = TextEditingController();
    final focus = FocusNode();
    final scroll = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(controller: input, focusNode: focus),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: input,
                  builder: (context, value, _) => SearchResults(
                    value.text,
                    child: CustomScrollView(
                      controller: scroll,
                      slivers: [
                        SearchResults.sliver(
                          value.text,
                          child: SliverToBoxAdapter(
                            child: Text(
                              value.text.isEmpty
                                  ? 'All'
                                  : 'Result ${value.text}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    for (final text in ['a', 'ab', 'abc', 'a', '']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(focus.hasFocus, isTrue);
      expect(input.selection.extentOffset, text.length);
      expect(scroll.positions, hasLength(1));
    }
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    input.dispose();
    focus.dispose();
    scroll.dispose();
  });
  test(
    'offline rescan checks actual GGUF files and concurrent path updates',
    () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final good = File('${dir.path}/good.gguf');
      final bad = File('${dir.path}/bad.gguf');
      final bytes = ByteData(128)
        ..setUint32(0, 0x47475546)
        ..setUint32(4, 3, Endian.little)
        ..setUint64(8, 1, Endian.little);
      await good.writeAsBytes(bytes.buffer.asUint8List());
      await bad.writeAsString('GGUF');
      await Future.wait([
        UserModels.addDownloadedModel('good', good.path),
        UserModels.addDownloadedModel('bad', bad.path),
      ]);
      expect(await UserModels.loadDownloadedModelPaths(), hasLength(2));
      Future<Map<String, bool>> scan() => ModelsBackendUtils.collectFileStates([
        {'id': 'good'},
        {'id': 'bad'},
      ], dir.path);
      expect(await scan(), {'good': true, 'bad': false});
      await good.writeAsBytes(bytes.buffer.asUint8List(0, 64));
      expect((await scan())['good'], isFalse);
      await good.delete();
      expect((await scan())['good'], isFalse);
    },
  );
  test('declared RAM takes priority and storage reserves a buffer', () {
    CompatibilityStatus check(int ram, int disk) =>
        ModelsBackendUtils.getCompatibilityStatus(
          sys: SystemInfoData(
            deviceMemory: 4096,
            freeStorage: disk,
            totalStorage: 12000,
            usedMemory: 0,
          ),
          modelSizeInMB: 1000,
          requiredRamMB: ram,
        );
    expect(check(5000, 8000), CompatibilityStatus.insufficientRAM);
    expect(check(3000, 1050), CompatibilityStatus.insufficientStorage);
    expect(check(3000, 1200), CompatibilityStatus.compatible);
  });
}
