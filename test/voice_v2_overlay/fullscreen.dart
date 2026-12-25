part of '../voice_v2_overlay_test.dart';

void _registerFullscreen() {
  testWidgets(
    'expanded overlay has no rectangular dim edge above the controls',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      final voice = _OverlayVoice(VoiceState.listening);
      final panelHeight = ValueNotifier<double>(80);
      addTearDown(input.dispose);
      addTearDown(panelHeight.dispose);
      input.setVoiceModeActive(true);

      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: true,
      );
      await tester.tap(find.byType(VoiceOrb));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const ValueKey('voice_stage_dim')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the fullscreen stage shows live state without exposing the transcript',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      final voice = _OverlayVoice(
        VoiceState.listening,
        transcript: 'these words must never render',
      );
      final panelHeight = ValueNotifier<double>(80);
      addTearDown(input.dispose);
      addTearDown(panelHeight.dispose);
      input.setVoiceModeActive(true);

      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: true,
      );
      await tester.tap(find.byType(VoiceOrb));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));

      // The stage gives a clear recording state while keeping the partial
      // transcript in the normal chat pipeline.
      expect(find.byKey(const ValueKey('voice_stage_dim')), findsNothing);
      expect(find.byType(VoiceOrb), findsOneWidget);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice_activity_bars')), findsOneWidget);
      expect(find.text('these words must never render'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'daily-limit failure stays clear on narrow screens at 200% text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider()..setVoiceModeActive(true);
      final panelHeight = ValueNotifier<double>(80);
      addTearDown(input.dispose);
      addTearDown(panelHeight.dispose);

      await _pumpOverlay(
        tester,
        input: input,
        voice: _OverlayVoice(VoiceState.failed, exhausted: true),
        panelHeight: panelHeight,
        active: true,
        textScale: 2,
      );

      expect(
        find.text("You've used today's voice time. It renews after midnight."),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fullscreen status and orb fit a short landscape viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final input = InputProvider()..setVoiceModeActive(true);
    final panelHeight = ValueNotifier<double>(64);
    addTearDown(input.dispose);
    addTearDown(panelHeight.dispose);

    await _pumpOverlay(
      tester,
      input: input,
      voice: _OverlayVoice(VoiceState.listening),
      panelHeight: panelHeight,
      active: true,
    );
    await tester.tap(find.byType(VoiceOrb));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));

    final status = find.byKey(const ValueKey('voice_live_status'));
    final orb = find.byType(VoiceOrb);
    expect(tester.getTopLeft(status).dy, greaterThanOrEqualTo(0));
    expect(
      tester.getBottomLeft(status).dy,
      lessThanOrEqualTo(tester.getTopLeft(orb).dy),
    );
    expect(tester.getBottomRight(orb).dy, lessThanOrEqualTo(240));
    expect(tester.takeException(), isNull);
  });

  testWidgets('live listening surface matches its visual contract', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final input = InputProvider()..setVoiceOverlayExpanded(true);
    final panelHeight = ValueNotifier<double>(92);
    addTearDown(panelHeight.dispose);
    await _pumpOverlay(
      tester,
      input: input,
      voice: _OverlayVoice(VoiceState.listening),
      panelHeight: panelHeight,
      active: true,
    );
    await tester.pump(const Duration(milliseconds: 600));

    await expectLater(
      find.byKey(const ValueKey('voice_live_status')),
      matchesGoldenFile('goldens/voice_live_listening.png'),
    );
  });

  testWidgets(
    'repeated compact/fullscreen cycles keep one orb and accumulate nothing',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      final voice = _OverlayVoice(VoiceState.listening);
      final panelHeight = ValueNotifier<double>(80);
      addTearDown(input.dispose);
      addTearDown(panelHeight.dispose);
      input.setVoiceModeActive(true);

      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: true,
      );

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(VoiceOrb));
        // Two-step pump (the expansion ticker establishes its start time on
        // the first tick after forward()): start, then advance through the
        // whole 420ms expansion.
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 600));
        expect(input.isVoiceOverlayExpanded, isTrue);
        expect(find.byType(VoiceOrb), findsOneWidget);

        await tester.tap(find.byType(VoiceOrb));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 600));
        expect(input.isVoiceOverlayExpanded, isFalse);
        expect(find.byType(VoiceOrb), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'entry and exit animation frames keep every opacity inside [0, 1]',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      final voice = _OverlayVoice(VoiceState.listening);
      final panelHeight = ValueNotifier<double>(80);
      var exits = 0;
      addTearDown(input.dispose);
      addTearDown(panelHeight.dispose);

      // Mount WITHOUT advancing the clock: the presence animation must be
      // traversed frame by frame. A single 400ms pump jumps the controller
      // to completion without ever BUILDING the easeOutBack overshoot region
      // (~80% progress, presence ≈ 1.05) — which is why the device crashed
      // on the Opacity assertion while these tests stayed green.
      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: true,
        initialPump: Duration.zero,
      );

      // Entry: step through the whole presence animation (380ms) at frame
      // granularity, asserting every built Opacity stays in range. The old
      // easeOutBack-driven opacity crashed mid-entry here.
      for (var i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        final opacities = tester
            .widgetList<Opacity>(find.byType(Opacity))
            .map((widget) => widget.opacity);
        for (final opacity in opacities) {
          expect(opacity, inInclusiveRange(0.0, 1.0));
        }
      }
      expect(tester.takeException(), isNull);

      // Exit: the reverse pass goes back through the same overshoot region
      // and reports completion to the host when fully faded.
      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: false,
        initialPump: Duration.zero,
        onExited: () => exits++,
      );
      for (var i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        expect(tester.takeException(), isNull);
      }
      expect(exits, 1, reason: 'the exit animation reports completion');
    },
  );
}
