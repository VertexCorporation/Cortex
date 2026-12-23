import 'package:cortex/axon/inbox/tile/mobile_title.dart';
import 'package:cortex/plugins/catalog.dart';
import 'package:cortex/security/identity.dart';
import 'package:cortex/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  test('verification methods respect linked providers and email', () {
    expect(verificationMethods(['google.com'], hasEmail: true), ['google.com']);
    expect(verificationMethods(['password', 'apple.com'], hasEmail: true),
        ['apple.com', 'password']);
    expect(verificationMethods(['password'], hasEmail: false), isEmpty);
  });

  test('plugin placeholders fill the viewport and paginate by half', () {
    expect(pluginSkeletonRows(650, 112), 6);
    expect(pluginSkeletonRows(650, 112, more: true), 3);
    expect(pluginSkeletonRows(900, 112, more: true), 5);
  });

  testWidgets('only generating titles shimmer and fade on completion', (t) async {
    Widget page(bool busy) => MaterialApp(home: Scaffold(body: Column(children: [
      AnimatedChatTitle(title: 'one', generating: busy,
          style: const TextStyle(color: Colors.black)),
      const AnimatedChatTitle(title: 'two', style: TextStyle(color: Colors.black)),
    ])));
    await t.pumpWidget(page(false));
    expect(find.byType(Shimmer), findsNothing);
    await t.pumpWidget(page(true));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsOneWidget);
    await t.pumpWidget(page(false));
    await t.pump(const Duration(milliseconds: 80));
    expect(find.byType(Shimmer), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byType(Shimmer), findsNothing);
  });

  testWidgets('secondary views keep a shared grip and typed results', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('home'))));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    final result = nav.push(cortexPanelRoute<int>(
      builder: (_) => const Scaffold(body: Text('detail')),
    ));
    await t.pumpAndSettle();
    expect(find.byType(PanelGrip), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    nav.pop(7);
    await t.pumpAndSettle();
    expect(await result, 7);
  });
}
