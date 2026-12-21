import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/user.dart';
import 'package:cortex/library/providers/local.dart';
import 'package:cortex/settings/sections/storage.dart';
import 'package:cortex/settings/services/storage.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _mb = 1024 * 1024;

class _FakeStorage extends DeviceStorage {
  int cache = 42 * _mb;
  bool fail = false;
  int measured = 0;
  final models = [
    StoredModel(
      '/x/qwen.gguf',
      2 * 1024 * _mb,
      DateTime(2026),
      id: 'qwen',
      registered: true,
    ),
    StoredModel(
      '/x/old.gguf',
      700 * _mb,
      DateTime(2026),
      id: 'old',
      registered: false,
    ),
  ];
  final documents = [
    StoredFile('/d/a/Rapor.docx', 3 * _mb, DateTime(2026)),
  ];

  @override
  Future<StorageReport> measure({Iterable<String> keep = const []}) async {
    measured++;
    if (fail) throw StateError('scan');
    int sum(List<StoredFile> files) => files.fold(0, (s, f) => s + f.bytes);
    return StorageReport(
      {
        StorageKind.models: sum(models),
        StorageKind.files: sum(documents),
        StorageKind.chats: 18 * _mb,
        StorageKind.cache: cache,
      },
      [...models],
      [...documents],
    );
  }

  @override
  Future<int> clearCache({Iterable<String> keep = const []}) async {
    final freed = cache;
    cache = 0;
    return freed;
  }

  @override
  Future<void> delete(StoredFile file) async {
    if (fail) throw StateError('delete');
    models.remove(file);
    documents.remove(file);
  }
}

void main() {
  late _FakeStorage storage;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    storage = _FakeStorage();
  });

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    await tester.pumpWidget(
      // Not initialized, so it must not be disposed by the provider either.
      ChangeNotifierProvider.value(
        value: ModelLocalStateProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('tr'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => openPreferences(
                  ctx,
                  PreferencePage.device,
                  AppLocalizations.of(ctx)!.prefDevice,
                  first: StorageSection(storage: storage),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  test('sizes use the separator of the language', () {
    expect(formatBytes(0, 'en'), '0 B');
    expect(formatBytes(1536, 'en'), '2 KB');
    expect(formatBytes((3.4 * 1024 * _mb).round(), 'tr'), '3,4 GB');
    expect(formatBytes((3.4 * 1024 * _mb).round(), 'en'), '3.4 GB');
  });

  testWidgets('shows usage and clears the cache in place', (tester) async {
    await open(tester);
    expect(find.text('Veriler ve senkronizasyon'), findsOneWidget);
    expect(find.text('Bu cihazda kullanılan'), findsOneWidget);
    expect(find.text('42,0 MB'), findsNWidgets(2));
    await tap(tester, 'Önbelleği temizle');
    expect(find.text('42,0 MB yer açıldı'), findsOneWidget);
    expect(find.text('0 B'), findsNWidgets(3));
    expect(find.text('Kaydet'), findsOneWidget);
  });

  testWidgets('a download is removed only after confirmation', (tester) async {
    await UserModels.addDownloadedModel('qwen', '/x/qwen.gguf');
    await open(tester);
    await tap(tester, 'İndirilenleri yönet');
    expect(find.text('Kullanılmayan dosyalar'), findsOneWidget);

    await tap(tester, 'Rapor.docx');
    expect(find.textContaining('geri getirilemez'), findsOneWidget);
    await tap(tester, 'İptal');
    expect(storage.documents, hasLength(1));

    await tap(tester, 'Rapor.docx');
    await tap(tester, 'Sil');
    expect(storage.documents, isEmpty);
    expect(find.text('Rapor.docx'), findsNothing);

    await tap(tester, 'old');
    await tap(tester, 'Sil');
    expect(storage.models.map((m) => m.id), ['qwen']);
    expect(find.text('Kullanılmayan dosyalar'), findsNothing);

    // Closing the list refreshes the totals behind it.
    final before = storage.measured;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(storage.measured, before + 1);
  });

  testWidgets('failures are shown and can be retried', (tester) async {
    storage.fail = true;
    await open(tester);
    expect(find.text('Tekrar Dene'), findsOneWidget);
    storage.fail = false;
    await tap(tester, 'Tekrar Dene');
    await tap(tester, 'İndirilenleri yönet');
    storage.fail = true;
    await tap(tester, 'Rapor.docx');
    await tap(tester, 'Sil');
    expect(find.text('Rapor.docx'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, scale: 1.5);
    await tap(tester, 'İndirilenleri yönet');
    expect(tester.takeException(), isNull);
  });
}
