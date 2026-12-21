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
