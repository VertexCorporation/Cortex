import 'dart:io';
import 'dart:ui' as ui;
import 'package:cortex/chat/screen/widgets/chat_pull.dart';
import 'package:cortex/sheet_motion.dart';
import 'package:cortex/startup/welcome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final register in [false, true]) {
    testWidgets('outside tap closes compact account panel (register=$register)', (t) async {
      final nav = GlobalKey<NavigatorState>();
      final motion = WelcomeMotion();
      addTearDown(motion.dispose);
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
      nav.currentState!.push(WelcomeRoute((_) => Welcome(
        motion: motion, registering: register, intro: '', invitation: '',
        form: const Text('Account'), busy: false,
      ), compact: true));
      await t.pumpAndSettle();
      await t.tap(find.text('Account'));
      await t.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      await t.tapAt(const Offset(120, 30));
      await t.pumpAndSettle();
      expect(find.text('Account'), findsNothing);
    });
  }

  testWidgets('right swipe reaches drawer, reversal and pointer cancel do nothing', (t) async {
    var drawer = 0;
    var actions = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: GestureDetector(
      onHorizontalDragStart: (_) => drawer++,
      child: ChatPull(
        bottom: 80, label: 'New',
        onNew: () => actions++,
        onSync: () async { actions++; return true; },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          children: const [Text('Short chat')],
        ),
      ),
    ))));
    const origin = Offset(320, 350);
    await t.dragFrom(origin, const Offset(165, 0));
    await t.pumpAndSettle();
    expect(drawer, 1);
    for (final step in [const Offset(-8, 0), const Offset(0, -8)]) {
      for (final cancel in [true, false]) {
        final gesture = await t.startGesture(origin);
        for (var i = 0; i < 24; i++) {
          await gesture.moveBy(step);
        }
        await t.pump();
        if (cancel) {
          await gesture.cancel();
        } else {
          await gesture.moveBy(step * -11);
          await gesture.up();
        }
        await t.pumpAndSettle();
        expect(actions, 0);
      }
    }
    expect(drawer, 1);
  });

  for (final side in [false, true]) {
    testWidgets('release once at threshold, side=$side', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      const export = bool.fromEnvironment('EXPORT_PULL');
      if (export) {
        for (final font in {'Inter': 'assets/fonts/inter/Inter-Regular.ttf',
          'MaterialIcons': 'fonts/MaterialIcons-Regular.otf'}.entries) {
          await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
        }
      }
      var calls = 0;
      final key = GlobalKey();
      final state = ValueNotifier(0);
      addTearDown(state.dispose);
      await t.pumpWidget(MaterialApp(
        theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Colors.black),
        home: RepaintBoundary(key: key, child: Scaffold(body: DefaultTextStyle(
          style: const TextStyle(fontSize: 16, height: 1.45, fontFamily: 'Inter', color: Colors.white),
          child: Stack(children: [
            ValueListenableBuilder<int>(valueListenable: state, builder: (_, value, _) =>
              value == 1 ? const Center(child: Text('Yeni Sohbet')) : ChatPull(
                bottom: 94, label: 'Yeni Sohbet',
                onNew: () { calls++; state.value = 1; },
                onSync: () async {
                  calls++;
                  await Future<void>.delayed(const Duration(milliseconds: 1000));
                  state.value = 2;
                  return true;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(20, 188, 20, 94),
                  children: [
                    Align(alignment: Alignment.centerRight, child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                      decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(24)),
                      child: const Text('Bugünkü planım neydi?'))),
                    const SizedBox(height: 34),
                    const Text('Bugün üç işin var.\n\n09.00    Ekiple toplantı\n\n13.30    Sunum provası\n\n17.00    Mentor görüşmesi'),
                    const SizedBox(height: 22),
                    const Row(children: [Icon(Icons.copy_outlined, size: 18), SizedBox(width: 20),
                      Icon(Icons.volume_up_outlined, size: 20), SizedBox(width: 20), Icon(Icons.more_horiz)]),
                    if (value == 2) const Text('\nGörüşme 17.30’a alındı.'),
                  ],
                ),
              )),
            const Positioned(top: 48, left: 22, right: 22, child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Icon(Icons.menu_rounded), Text('Cortex'), Icon(Icons.edit_outlined)])),
            Positioned(bottom: 30, left: 14, right: 14, child: Container(
              decoration: BoxDecoration(color: const Color(0xff191919),
                borderRadius: BorderRadius.circular(32), border: Border.all(color: Colors.white24)),
              padding: const EdgeInsets.all(16),
              child: const Row(children: [Icon(Icons.add), SizedBox(width: 16),
                Expanded(child: Text('Mesaj yaz', style: TextStyle(color: Colors.white54))),
                Icon(Icons.mic_none_rounded)]))),
          ]),
        ))),
      ));
      await t.pumpAndSettle();
      Future<void> frame(int i) async {
        await t.pump(const Duration(milliseconds: 33));
        if (!export) return;
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/pull/${side ? "left" : "up"}-$i.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      const from = Offset(285, 590);
      final step = side ? const Offset(-4, 0) : const Offset(0, -4);
      await t.dragFrom(from, step * 14);
      await t.pumpAndSettle();
      expect(calls, 0);
      final gesture = await t.startGesture(from);
      for (var i = 0; i < 120; i++) {
        if (i >= 12 && i < 57) await gesture.moveBy(step);
        if (i == 66) {
          expect(calls, 0);
          await gesture.up();
        }
        await frame(i);
      }
      await t.pumpAndSettle();
      expect(calls, 1);
      expect(state.value, side ? 2 : 1);
    });
  }
}
