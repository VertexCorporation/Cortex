import 'package:cortex/integrations/catalog.dart';
import 'package:cortex/integrations/screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCatalog implements Catalog {
  bool offline = false;
  String? mode, removed;
  @override
  Future<PageResult> list(String language, String query, String? cursor) async {
    if (offline) throw StateError('Offline');
    if (cursor != null)
      return (
        items: [
          const Toolkit('notes', 'Notes', connected: true, account: 'abc'),
        ],
        next: null,
      );
    return (items: [const Toolkit('sample', 'Sample')], next: 'more');
  }

  @override
  Future<void> permission(String slug, String value) async {
    mode = value;
  }

  @override
  Future<void> disconnect(String account) async {
    removed = account;
  }

  @override
  Future<Uri> connect(String slug) async => throw StateError('Unavailable');
}

void main() {
  test('only accept secure Composio auth links', () {
    expect(
      isConnectLink(Uri.parse('https://connect.composio.dev/link')),
      isTrue,
    );
    for (final url in [
      'http://connect.composio.dev',
      'https://composio.dev.example.org',
      'https://a@composio.dev',
      'https://composio.dev:1234',
      'javascript:alert(1)',
    ]) {
      expect(isConnectLink(Uri.parse(url)), isFalse);
    }
  });
  testWidgets(
    'signed out preview can search without offering account actions',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: IntegrationsScreen()));
      await tester.enterText(find.byType(TextField), 'git');
      await tester.pumpAndSettle();
      expect(find.text('Gmail'), findsNothing);
      await tester.tap(find.text('GitHub'));
      await tester.pumpAndSettle();
      expect(find.text('View on Composio'), findsOneWidget);
      expect(find.text('Connect account'), findsNothing);
    },
  );
  testWidgets(
    'outage preview retries the live catalog and failed connection stays unlinked',
    (tester) async {
      final api = FakeCatalog()..offline = true;
      await tester.pumpWidget(
        MaterialApp(home: IntegrationsScreen(catalog: api)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Composio preview'), findsOneWidget);
      api.offline = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sample'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connect account'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not complete the action. Try again.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsNothing);
    },
  );
  testWidgets(
    'connected filter supports paging and confirms sensitive actions',
    (tester) async {
      final api = FakeCatalog();
      await tester.pumpWidget(
        MaterialApp(home: IntegrationsScreen(catalog: api)),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        await tester.tap(find.text(text).last);
        await tester.pumpAndSettle();
      }

      await tap('Connected');
      await tap('Show more');
      expect(find.text('Sample'), findsNothing);
      await tap('Notes');
      await tap('Allow without asking');
      expect(api.mode, isNull);
      await tap('Cancel');
      await tap('Notes');
      await tap('Disconnect');
      expect(api.removed, isNull);
      await tap('Disconnect');
      expect(api.removed, 'abc');
      await tap('Show more');
      await tap('Notes');
      await tap('Read only');
      expect(api.mode, 'read_only');
    },
  );
}
