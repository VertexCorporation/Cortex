part of '../voice_v2_overlay_test.dart';

void _registerOrb() {
  testWidgets(
    'the compact orb floats above the composer and tracks its height',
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

      await _pumpOverlay(
        tester,
        input: input,
        voice: voice,
        panelHeight: panelHeight,
        active: true,
      );
      expect(find.byType(VoiceOrb), findsOneWidget);
      final orb = tester.getCenter(find.byType(VoiceOrb));
      final composerTop = 800 - 80;
      expect(orb.dy, lessThan(composerTop - 10));
      expect(input.isVoiceOverlayExpanded, isFalse);

      // Attachments/edit growth: a taller composer pushes the orb upward.
      panelHeight.value = 200;
      await tester.pump(const Duration(milliseconds: 120));
      final orbTaller = tester.getCenter(find.byType(VoiceOrb));
      expect(orbTaller.dy, lessThan(orb.dy - 100));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tapping the orb expands to fullscreen and collapses back', (
    tester,
  ) async {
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
    final compactCenter = tester.getCenter(find.byType(VoiceOrb));

    // The expansion controller's ticker only establishes its start time on the
    // first tick after forward(): pump once to start, once to advance through
    // the whole 420 ms expansion (pumpAndSettle is unusable — the orb's shader
    // ticker animates forever).
    await tester.tap(find.byType(VoiceOrb));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(input.isVoiceOverlayExpanded, isTrue);
    final fullCenter = tester.getCenter(find.byType(VoiceOrb));
    // The orb settled at the SafeArea's true vertical center (an inset-less
    // 800pt test surface → 400; the retired 0.40·h anchor rode high under
    // the notch on real devices).
    expect(fullCenter.dy, lessThan(compactCenter.dy - 200));
    expect((fullCenter.dy - 400).abs(), lessThan(40));

    // Tapping again collapses back to compact.
    await tester.tap(find.byType(VoiceOrb));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(input.isVoiceOverlayExpanded, isFalse);
    final backCenter = tester.getCenter(find.byType(VoiceOrb));
    expect((backCenter.dy - compactCenter.dy).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'orb grows from capsule and expanded center excludes system insets',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 32);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      final input = InputProvider()..setVoiceModeActive(true);
      final panel = ValueNotifier<double>(80);
      addTearDown(input.dispose);
      addTearDown(panel.dispose);
      await _pumpOverlay(
        tester,
        input: input,
        voice: _OverlayVoice(VoiceState.listening),
        panelHeight: panel,
        active: true,
        initialPump: Duration.zero,
      );
      final origin = tester.getCenter(find.byType(VoiceOrb));
      expect(origin.dy, closeTo(800 - 80 + 40 - 18, 1));
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.getCenter(find.byType(VoiceOrb)).dy, lessThan(origin.dy));
      await tester.tap(find.byType(VoiceOrb));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        tester.getCenter(find.byType(VoiceOrb)).dy,
        closeTo(32 + (800 - 32) / 2, 1),
      );
      expect(tester.getSize(find.byType(VoiceOrb)).width, closeTo(224, 1));
    },
  );

  testWidgets('deactivating animates the orb away and reports completion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final input = InputProvider();
    final voice = _OverlayVoice(VoiceState.listening);
    final panelHeight = ValueNotifier<double>(80);
    addTearDown(input.dispose);
    addTearDown(panelHeight.dispose);

    var exited = false;
    await _pumpOverlay(
      tester,
      input: input,
      voice: voice,
      panelHeight: panelHeight,
      active: true,
      onExited: () => exited = true,
    );
    expect(find.byType(VoiceOrb), findsOneWidget);

    // X pressed elsewhere: the host deactivates while the exit fades.
    await _pumpOverlay(
      tester,
      input: input,
      voice: voice,
      panelHeight: panelHeight,
      active: false,
      onExited: () => exited = true,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(exited, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final expanded in [false, true]) {
    testWidgets(
      'voice entry from expanded=$expanded grows controls without double movement',
      (tester) async {
        tester.view.physicalSize = const Size(390, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final input = InputProvider();
        final focus = FocusNode();
        addTearDown(input.dispose);
        addTearDown(focus.dispose);
        await _pumpComposerVoice(tester, input: input, composerFocus: focus);
        if (expanded) {
          focus.requestFocus();
          await tester.pumpAndSettle();
        }
        final button = find.byType(AddPhotoButton);
        final before = tester.getCenter(button);
        final width = tester.getSize(button).width;
        input.setVoiceModeActive(true);
        focus.unfocus();
        await tester.pump();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          if (expanded) {
            expect(tester.getCenter(button).dx, closeTo(before.dx, 0.1));
          }
          final x = find.descendant(
            of: find.byKey(const ValueKey('voice_exit')),
            matching: find.byType(SvgPicture),
          );
          expect(
            tester.getSize(x),
            const Size(CortexDesign.icon, CortexDesign.icon),
          );
        }
        expect(tester.getSize(button).width, greaterThan(width));
        if (!expanded) expect(tester.getCenter(button).dx, lessThan(before.dx));
        final frame = tester
            .widgetList<Container>(
              find.descendant(of: button, matching: find.byType(Container)),
            )
            .map((w) => w.decoration)
            .whereType<BoxDecoration>()
            .first;
        expect((frame.border! as Border).top.color, AppColors.border);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'voice activation hides the capsule and immediately offers Flow/X',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      addTearDown(input.dispose);
      input.setVoiceModeActive(true);
      await _pumpComposerVoice(tester, input: input);

      // The field is the voice session's read-only surface: no IME, no focus.
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      final textField = tester.widget<TextField>(field);
      expect(
        textField.readOnly,
        isTrue,
        reason: 'the voice session owns the input path',
      );
      expect(
        textField.canRequestFocus,
        isFalse,
        reason: 'the keyboard may never reopen over the orb',
      );

      // The dictation mic is gone — Voice Mode owns the microphone. The button
      // stays mounted so the row's layout does not reflow, but it renders as
      // pure zero-size shrink.
      final mic = find.byType(MicButton);
      expect(mic, findsOneWidget);
      expect(
        tester.getSize(mic),
        Size.zero,
        reason: 'the mic must render at zero size during voice mode',
      );

      expect(find.byKey(const ValueKey('plus_icon')), findsNothing);
      expect(
        find.byKey(const ValueKey('flow_icon')).hitTestable(),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('voice_chat')), findsNothing);
      expect(
        find.byKey(const ValueKey('voice_exit')).hitTestable(),
        findsOneWidget,
      );

      final capsuleOpacity = tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('composer_capsule')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      expect(capsuleOpacity, 0.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fullscreen hides ONLY the capsule — Flow and X remain, hittable, and exit',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = InputProvider();
      final voice = _OverlayVoice(VoiceState.listening);
      addTearDown(input.dispose);
      input.setVoiceModeActive(true);
      await _pumpComposerVoice(tester, input: input, voice: voice);

      input.setVoiceOverlayExpanded(true);
      await tester.pumpAndSettle();

      // ONLY the center capsule dissolves — its own scale + opacity channel.
      final capsuleOpacity = tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('composer_capsule')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      expect(capsuleOpacity, 0.0);
      expect(find.byKey(const ValueKey('composer_capsule')), findsOneWidget);

      // The LEFT shell crossfaded into Flow INSIDE the same button: present
      // at full size and hittable — never scaled or faded away.
      final flow = find.byKey(const ValueKey('flow_icon'));
      expect(flow, findsOneWidget);
      expect(find.byKey(const ValueKey('plus_icon')), findsNothing);
      expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
      expect(
        tester.getSize(find.byType(AddPhotoButton)).width,
        greaterThan(30),
        reason: 'the + shell keeps its full size (no inherited shrink)',
      );

      // The RIGHT shell crossfaded into X: present and hittable.
      final x = find.byKey(const ValueKey('voice_exit'));
      expect(x, findsOneWidget);
      expect(x.hitTestable(), findsOneWidget);
      expect(
        tester.getSize(x).width,
        greaterThan(30),
        reason: 'the X shell keeps its full size (no inherited shrink)',
      );

      // Flow tap routes to the service's own toggle, exactly once.
      await tester.tap(flow);
      await tester.pumpAndSettle();
      expect(voice.toggleFlowCalls, 1);

      input.setVoiceOverlayExpanded(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('plus_icon')), findsNothing);
      expect(flow.hitTestable(), findsOneWidget);
      expect(x.hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.byKey(const ValueKey('composer_capsule')),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        0,
      );

      // X tears the voice session and the whole UI mode down.
      await tester.tap(x);
      await tester.pumpAndSettle();
      expect(voice.stopSessionCalls, 1);
      expect(input.isVoiceModeActive, isFalse);
      expect(input.isVoiceOverlayExpanded, isFalse);

      // Only X restores the original controls.
      expect(find.byKey(const ValueKey('plus_icon')), findsOneWidget);
      expect(find.byKey(const ValueKey('voice_chat')), findsOneWidget);
      expect(find.byKey(const ValueKey('flow_icon')), findsNothing);
      expect(find.byKey(const ValueKey('voice_exit')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
