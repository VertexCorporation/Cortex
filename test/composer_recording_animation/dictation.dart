part of '../composer_recording_animation_test.dart';

void _registerDictation() {
  testWidgets('dictation waveform takes over the field slot and clears on stop',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    // No dictation, no wave.
    expect(find.byType(WaveformVisualizer), findsNothing);

    input.setVoiceRecording(true);
    await tester.pump(); // the sheet mounts and starts fading in
    expect(find.byType(WaveformVisualizer), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 125)); // mid-fade
    expect(find.byType(WaveformVisualizer), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 125)); // fade complete
    expect(find.byType(WaveformVisualizer), findsOneWidget);

    // The sheet spans the field's own box, so the wave lives inside the
    // capsule border and never reaches the detached bubbles.
    final fieldRect = tester.getRect(find.byType(TextField));
    final waveRect = tester.getRect(find.byType(WaveformVisualizer));
    expect(waveRect.left, greaterThanOrEqualTo(fieldRect.left));
    expect(waveRect.right, lessThanOrEqualTo(fieldRect.right));
    expect(waveRect.top, closeTo(fieldRect.top, 0.5));
    expect(waveRect.bottom, closeTo(fieldRect.bottom, 0.5));

    input.setVoiceRecording(false);
    await tester.pump(); // starts the exit fade
    await tester.pumpAndSettle(); // finishes it and disposes the ticker
    expect(find.byType(WaveformVisualizer), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets('dictation wave dissolves into symmetric fog at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final input = InputProvider();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      // No fog while the user is simply typing — the effect belongs to
      // dictation alone.
      expect(find.byWidgetPredicate((w) => w is EdgeFog && w.showStart), findsNothing);

      input.setVoiceRecording(true);
      // The waveform runs its own ticker, so pumpAndSettle would spin
      // forever while dictation runs; bounded pumps carry the 250ms
      // capsule morph and the sheet's fade instead.
      // forward() is started from a post-frame callback, so the ticker's
      // first frame is consumed capturing its start time (zero elapsed) —
      // one extra bounded frame must run before the 300ms advance.
      await tester.pump(); // mounts the dictation frame; starts forward() post-frame
      await tester.pump(); // the expand ticker's first frame, still zero elapsed
      await tester
          .pump(const Duration(milliseconds: 300)); // carries the morph to its end

      final fieldRect = tester.getRect(find.byType(TextField));
      final waveMask = find.byWidgetPredicate((w) => w is EdgeFog && w.showStart);
      final rect = tester.getRect(waveMask);
      final mask = tester.widget<EdgeFog>(waveMask);
      expect(mask.showEnd, isTrue);
      expect(mask.startFogWidth, mask.endFogWidth);
      expect(rect.left, greaterThanOrEqualTo(fieldRect.left));
      expect(rect.right, lessThanOrEqualTo(fieldRect.right));
      expect(rect.width, greaterThan(mask.startFogWidth + mask.endFogWidth));
      expect(rect.center.dx, closeTo(fieldRect.center.dx, .5));
      expect(find.byKey(const ValueKey('stop')).hitTestable(),
          findsOneWidget);

      // Dictation ends and the fog leaves with the sheet.
      input.setVoiceRecording(false);
      await tester.pump(); // starts the exit fade
      await tester.pumpAndSettle(); // finishes it and disposes the ticker
      expect(find.byWidgetPredicate((w) => w is EdgeFog && w.showStart), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('hint sits with equal padding above and below the text',
      (tester) async {
    final loc = await AppLocalizations.delegate.load(const Locale('en'));
    for (final width in [320.0, 390.0, 800.0]) {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      final input = InputProvider();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('chat_input_field')),
      );
      expect(field.decoration?.filled, isFalse);
      expect(field.decoration?.counterText, '');
      expect(find.textContaining(RegExp(r'^0\s*/\s*\d+')), findsNothing);

      void expectEqualPadding(String hintLabel) {
        final fieldRect = tester.getRect(find.byType(TextField));
        // The decorator's own hint, sharing the field's exact style and
        // slot — vertically centered by construction, not by an overlay.
        final hintRect = tester.getRect(find.text(hintLabel));
        final topGap = hintRect.top - fieldRect.top;
        final bottomGap = fieldRect.bottom - hintRect.bottom;
        // The decorator's symmetric content padding still applies...
        expect(topGap, greaterThanOrEqualTo(7.5));
        // ...and the shared line metrics center the hint, so the gaps match.
        expect((topGap - bottomGap).abs(), lessThan(0.5));
      }

      // Collapsed capsule — the short semantic label.
      expectEqualPadding(loc.messageHintShort);

      // Expanded capsule — the full label; the field box changes width,
      // not balance.
      focus.requestFocus();
      await tester.pumpAndSettle();
      expectEqualPadding(loc.messageHint);

      focus.unfocus();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });

  testWidgets('dictation toggles stay stable with semantics enabled',
      (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    // A live semantics owner walks the whole tree on every toggle — the
    // regime in which the child/parent render-object assertion fired on
    // device. The composer must toggle cleanly inside it, mid-animation
    // included.
    for (var i = 0; i < 3; i++) {
      input.setVoiceRecording(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150)); // mid-morph
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);
      input.setVoiceRecording(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    // Disposed explicitly in the body: the harness verifies handles at the
    // end of the test body, before addTearDown callbacks would run.
    semantics.dispose();
  });

  testWidgets('caret, hint and typed text share one layout geometry',
      (tester) async {
    final loc = await AppLocalizations.delegate.load(const Locale('en'));
    for (final width in [320.0, 390.0, 800.0]) {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      final input = InputProvider();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      focus.requestFocus();
      await tester.pumpAndSettle();

      // The field's responsive font size — the same formula the composer
      // uses.
      final base = width.clamp(0.0, 800.0);
      final double fontSize = base >= 600 ? base * 0.025 : base * 0.04;

      // The hint is the decorator's own — laid out in the editor's slot
      // with the field's exact style — and the caret is a dynamic fraction
      // of the same responsive font size: one geometry for hint, caret and
      // typed text at every screen width.
      final hint = tester.getRect(find.text(loc.messageHint));
      final editState =
          tester.state<EditableTextState>(find.byType(EditableText));
      final renderEditable = editState.renderEditable;
      final caretLocal =
          renderEditable.getLocalRectForCaret(const TextPosition(offset: 0));
      final caret = Rect.fromPoints(
        renderEditable.localToGlobal(caretLocal.topLeft),
        renderEditable.localToGlobal(caretLocal.bottomRight),
      );

      // Same origin: the caret sits immediately before the first glyph,
      // with no gap and no drift off the hint's line.
      expect((caret.left - hint.left).abs(), lessThan(1.0));
      expect((caret.top - hint.top).abs(), lessThan(2.0));
      // Shared line metrics: the caret and the hint run in one line box.
      expect((caret.height - hint.height).abs(), lessThan(2.0));
      // The stroke is a fraction of the responsive font size — never a
      // fixed fat bar — so at every screen width the bar stays a hairline.
      expect(caret.width, moreOrLessEquals(fontSize * 0.04, epsilon: 0.05));
      // Its reach past the hint's origin stays within a fraction of the
      // same responsive font size (the old fixed 2px bar reached 0.13em).
      expect(caret.right - hint.left, lessThan(fontSize * 0.07));

      // Typing lands at the exact insertion origin the hint occupies.
      text.value = const TextEditingValue(text: 'X');
      await tester.pumpAndSettle();
      final typed = tester.getRect(find.text('X'));
      expect((typed.left - hint.left).abs(), lessThan(1.0));

      await tester.pumpWidget(const SizedBox());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });

  testWidgets('fresh load shows the collapsed composer with every control',
      (tester) async {
    for (final width in [320.0, 390.0, 800.0]) {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      final input = InputProvider();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      // No focus, no feature mode, no taps — the state a cold app load
      // produces. The composer lands on stage in its collapsed capsule on
      // the very first frame: no third "absent" state, no entrance
      // animation to wait for.
      await _pumpComposer(tester, input: input, text: text, focus: focus);
      await tester.pumpAndSettle();

      // Findable (so not offstage anywhere) with real geometry, and every
      // control of the collapsed pill is hit-testable.
      final fieldFinder = find.byKey(const ValueKey('chat_input_field'));
      expect(fieldFinder, findsOneWidget);
      final collapsed = tester.getRect(fieldFinder);
      expect(collapsed.width, greaterThan(0));

      // The collapsed capsule is drawn at 85% of the share it used to fill
      // (0.68 of the reading band), floored on narrow phones where the
      // fixed control footprint — buttons, gaps, the field's own padding
      // and a 1.2em livable field — would otherwise crush the pill. The
      // expanded share is untouched, so the morph visibly grows the
      // capsule itself.
      final double available = width - 32; // readingInset is 16 at these widths
      final double buttonSize = (width * 0.086).clamp(32.0, 38.0);
      final double font = width >= 600 ? width * 0.025 : width * 0.04;
      final double minShare =
          ((8 + buttonSize + 14) + (8 + buttonSize * 2 + 4 + 14) + 6 + font * 1.2 + 12) /
              available;
      expect(
          tester
              .getRect(find.byKey(const ValueKey('composer_capsule')))
              .width,
          moreOrLessEquals(
              available * (0.68 * 0.85).clamp(minShare, 1.0),
              epsilon: 0.5));
      expect(find.byType(AddPhotoButton).hitTestable(), findsOneWidget);
      expect(find.byType(MicButton).hitTestable(), findsOneWidget);
      expect(
          find
              .byWidgetPredicate((w) =>
                  w.key is ValueKey<String> &&
                  const ['send', 'send_disabled', 'voice_chat', 'stop']
                      .contains((w.key as ValueKey<String>).value))
              .hitTestable()
              .evaluate(),
          isNotEmpty);

      // Focus expands the capsule — the one other state — and unfocusing
      // returns to the same collapsed geometry.
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.getRect(fieldFinder).width, greaterThan(collapsed.width));

      focus.unfocus();
      await tester.pumpAndSettle();
      expect(tester.getRect(fieldFinder).width,
          moreOrLessEquals(collapsed.width, epsilon: 0.5));

      // A selected feature mode expands the capsule too, and clearing it
      // collapses back — the two-state machine holds from every entry.
      input.setFeatureMode(ChatInputMode.study);
      await tester.pumpAndSettle();
      expect(tester.getRect(fieldFinder).width, greaterThan(collapsed.width));
      input.clearFeatureMode();
      await tester.pumpAndSettle();
      expect(tester.getRect(fieldFinder).width,
          moreOrLessEquals(collapsed.width, epsilon: 0.5));

      await tester.pumpWidget(const SizedBox());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });

  testWidgets('provider churn never leaves the composer absent',
      (tester) async {
    const width = 390.0;
    tester.view.physicalSize = const Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('chat_input_field'));

    // Dictation churn: the live waveform animates endlessly by design, so
    // sample fixed frames while it runs instead of settling. Mid-morph and
    // settled, the composer stays on stage; no state exists in which it
    // disappears.
    input.setVoiceRecording(true);
    await tester.pump();
    expect(tester.getRect(field).width, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getRect(field).width, greaterThan(0));
    expect(tester.takeException(), isNull);

    input.setVoiceRecording(false);
    await tester.pumpAndSettle();
    expect(tester.getRect(field).width, greaterThan(0));
    expect(tester.takeException(), isNull);

    // Feature-mode churn — the kind of flips a cold provider init can
    // emit — settles cleanly at every step.
    for (final churn in [
      () => input.setFeatureMode(ChatInputMode.study),
      () => input.clearFeatureMode(),
      () => input.setFeatureMode(ChatInputMode.offline),
      () => input.clearFeatureMode(),
    ]) {
      churn();
      await tester.pump();
      expect(tester.getRect(field).width, greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.getRect(field).width, greaterThan(0));
      expect(tester.takeException(), isNull);
    }

    // Navigation re-entry — teardown, then the panel rebuilt — lands
    // visible again, in the collapsed geometry.
    await tester.pumpWidget(const SizedBox());
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(tester.getRect(field).width, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'placeholder morphs between the two semantic labels with an anchored fade',
      (tester) async {
    final loc = await AppLocalizations.delegate.load(const Locale('en'));
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    final double fontSize = 390.0 * 0.04;
    final shortFinder = find.text(loc.messageHintShort);
    final fullFinder = find.text(loc.messageHint);

    // Collapsed: the short label at its normal intended size — rendered by
    // the decorator's own hint slot, never scaled, fitted or ellipsized.
    expect(shortFinder, findsOneWidget);
    expect(fullFinder, findsNothing);
    final shortText = tester.widget<Text>(shortFinder);
    expect(shortText.style!.fontSize, fontSize);
    expect(shortText.maxLines, 1);
    expect(shortText.overflow, isNot(TextOverflow.ellipsis));
    expect(
        find.descendant(
            of: find.byType(TextField), matching: find.byType(FittedBox)),
        findsNothing);

    // Expanding cross-fades to the full label on a shared start edge:
    // mid-transition both labels are on stage, pinned to the same left
    // origin, so the visible effect is the trailing portion fading in
    // beside an unmoving "Ask".
    focus.requestFocus();
    await tester.pump(); // builds the expanded state, starts the cross-fade
    await tester.pump(); // the cross-fade ticker's first frame (zero elapsed)
    await tester.pump(const Duration(milliseconds: 125)); // mid-fade
    final midShort = tester.getRect(shortFinder);
    final midFull = tester.getRect(fullFinder);
    expect(midFull.left, closeTo(midShort.left, 0.5));
    final fades = tester.widgetList<FadeTransition>(
        find.ancestor(of: fullFinder, matching: find.byType(FadeTransition)));
    expect(fades.any((f) => f.opacity.value > 0.0 && f.opacity.value < 1.0),
        isTrue);

    await tester.pumpAndSettle();
    expect(shortFinder, findsNothing);
    expect(fullFinder, findsOneWidget);
    final fullText = tester.widget<Text>(fullFinder);
    expect(fullText.style!.fontSize, fontSize);
    expect(fullText.overflow, isNot(TextOverflow.ellipsis));

    // Collapsing reverses the transition back to the short label.
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(shortFinder, findsOneWidget);
    expect(fullFinder, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
