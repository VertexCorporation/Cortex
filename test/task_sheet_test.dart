import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/tasks/screen.dart';
import 'package:cortex/tasks/service.dart';
import 'package:cortex/tasks/task.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Tasks extends TaskService {
  List<CortexTask> items = [];
  @override
  Future<List<CortexTask>> load() async => items;
  @override
  Future<void> save(List<CortexTask> tasks) async {
    items = List.of(tasks);
  }
}

void main() {
  for (final size in [const Size(320, 640), const Size(1024, 600)]) {
    testWidgets('Task editor adds, closes and reopens at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final service = _Tasks();
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeProvider('dark'),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: TasksScreen(service: service),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add').first);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Read notes');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(service.items.single.title, 'Read notes');
      expect(find.text('0 / 1'), findsOneWidget);
      await tester.tap(find.text('Reminders'));
      await tester.pumpAndSettle();
      expect(find.text('No matching tasks.'), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Read notes'), findsOneWidget);
      await tester.tap(find.byTooltip('Add').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
