part of '../composer_recording_animation_test.dart';

void _registerEditing() {
  testWidgets('a placeholder wider than the pill dissolves into right-edge fog',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final endFog = find.byWidgetPredicate((w) => w is EdgeFog && !w.showStart && w.showEnd);
    final startFog = find.byWidgetPredicate((w) => w is EdgeFog && w.showStart);

    // English fits in both states — no fog is ever mounted. The negative
    // check runs at a roomy 800px width: the test font draws every glyph
    // one em wide, so at 320 the full expanded label genuinely clips in
    // tests even though the real proportional font fits.
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();
    expect(endFog, findsNothing);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(endFog, findsNothing);
    await tester.pumpWidget(const SizedBox());

    // Narrow viewport for the overflow legs below.
    tester.view.physicalSize = const Size(320, 1000);

    // Czech's short label ("Zeptejte se") is wider than the collapsed
    // pill's content box: instead of a hard clip the label dissolves into
    // the field's own right-edge fog — painted, contained, never hit.
    final csInput = InputProvider();
    final csText = TextEditingController();
    final csFocus = FocusNode();
    addTearDown(csInput.dispose);
    addTearDown(csText.dispose);
    addTearDown(csFocus.dispose);
    final csLoc = await AppLocalizations.delegate.load(const Locale('cs'));
    await _pumpComposer(tester,
        input: csInput, text: csText, focus: csFocus, localizations: csLoc);
    await tester.pumpAndSettle();
    expect(find.text(csLoc.messageHintShort), findsOneWidget);
    final fieldRect = tester.getRect(find.byType(TextField));
    final fogRect = tester.getRect(endFog);
    expect(fogRect.right, lessThanOrEqualTo(fieldRect.right + 0.5));
    expect(fogRect.right - tester.widget<EdgeFog>(endFog).endFogWidth, greaterThan(fieldRect.left));
    expect(startFog, findsNothing);
    await tester.pumpWidget(const SizedBox());

    // Portuguese's full label ("Pergunte qualquer coisa") is wider than
    // even the expanded capsule's content box, and typing lifts the fog.
    final ptInput = InputProvider();
    final ptText = TextEditingController();
    final ptFocus = FocusNode();
    addTearDown(ptInput.dispose);
    addTearDown(ptText.dispose);
    addTearDown(ptFocus.dispose);
    final ptLoc = await AppLocalizations.delegate.load(const Locale('pt'));
    await _pumpComposer(tester,
        input: ptInput, text: ptText, focus: ptFocus, localizations: ptLoc);
    await tester.pumpAndSettle();
    ptFocus.requestFocus();
    await tester.pumpAndSettle();
    expect(find.text(ptLoc.messageHint), findsOneWidget);
    expect(endFog, findsOneWidget);
    await tester.enterText(find.byType(TextField), 'olá');
    await tester.pumpAndSettle();
    expect(endFog, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  // Regression: SizeTransition's vertical-axis default alignment is
  // AlignmentDirectional(-1, 0), which presses a child narrower than the
  // bar to the start edge. The edit banner is capsule-width, so it must
  // defend its own centering — exactly over the expanded capsule, never
  // flush against the left edge of the control bar.
  testWidgets('edit banner hugs the capsule and stays centered over the bar',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AnimationController(
        vsync: tester, duration: const Duration(milliseconds: 300));
    addTearDown(controller.dispose);
    final sizeFactor =
        CurvedAnimation(parent: controller, curve: Curves.easeOut);
    final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));
    final fade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));

    // Mirrors bottom.dart: a plain SizeTransition with the default
    // (start-pressing) alignment wrapping the banner inside the bottom bar.
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SizeTransition(
            sizeFactor: sizeFactor,
            axis: Axis.vertical,
            child: EditPanelWidget(
                slideAnimation: slide, fadeAnimation: fade, onCancel: () {}),
          ),
        ),
      ),
    ));
    controller.forward();
    await tester.pumpAndSettle();

    final banner = tester.getRect(find.byKey(const ValueKey('edit_banner')));
    final double inset = CortexDesign.readingInset(390) +
        composerCapsuleInset(390, expanded: true);
    // Same width as the expanded capsule…
    expect(banner.width, closeTo(390 - 2 * inset, 0.5));
    // …and centered on it, never pressed to the bar's start edge.
    expect(banner.left, closeTo(inset, 0.5));
    expect(banner.right, closeTo(390 - inset, 0.5));
  });

  // Regression: the banner needs breathing room over the composer capsule
  // below it. The panel's total height must exceed the banner by a visible
  // proportional gap, and that gap must sit strictly BELOW the banner — it
  // rides inside the panel's SizeTransition, so it collapses away with the
  // banner and never lingers once edit mode closes.
  testWidgets('edit banner keeps breathing room above the composer capsule',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AnimationController(
        vsync: tester, duration: const Duration(milliseconds: 300));
    addTearDown(controller.dispose);
    final sizeFactor =
        CurvedAnimation(parent: controller, curve: Curves.easeOut);
    final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));
    final fade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Column(
          // Mirrors bottom.dart: the panel column hands the SizeTransition
          // an unbounded height, so the panel shrink-wraps to its natural
          // (banner + gap) height instead of stretching to the screen.
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizeTransition(
              sizeFactor: sizeFactor,
              axis: Axis.vertical,
              child: EditPanelWidget(
                  slideAnimation: slide, fadeAnimation: fade, onCancel: () {}),
            ),
          ],
        ),
      ),
    ));
    controller.forward();
    await tester.pumpAndSettle();

    final banner = tester.getRect(find.byKey(const ValueKey('edit_banner')));
    final panel = tester.getRect(find.byType(EditPanelWidget));
    final double expectedGap = 1000 * 0.015; // phone: screenHeight * 0.015
    // A visible gap between the banner and the capsule below it…
    expect(panel.height - banner.height, closeTo(expectedGap, 0.5));
    // …placed strictly below the banner: the banner tops the panel.
    expect(banner.top, closeTo(panel.top, 0.5));
  });

  // Regression: content must never fall back into the compact pill. Text
  // sitting in the field — or a running dictation wave — keeps the
  // capsule and the input field expanded even without focus; only once
  // the text is gone and nothing else holds it open may it collapse
  // back into the resting pill.
  testWidgets('text or dictation holds the capsule open without focus',
      (tester) async {
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    final fieldFinder = find.byKey(const ValueKey('chat_input_field'));
    final collapsed = tester.getRect(fieldFinder);

    // Focusing expands the capsule…
    focus.requestFocus();
    await tester.pumpAndSettle();
    final expanded = tester.getRect(fieldFinder);
    expect(expanded.width, greaterThan(collapsed.width));

    // …and unfocusing while the words are still in the field must not
    // shrink it back into the pill.
    text.value = const TextEditingValue(text: 'hello cortex');
    await tester.pumpAndSettle();
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(fieldFinder).width, closeTo(expanded.width, 0.5));

    // Words alone — the field never focused at all — hold it open too.
    text.value = const TextEditingValue(text: '');
    await tester.pumpAndSettle();
    expect(tester.getRect(fieldFinder).width, closeTo(collapsed.width, 0.5));
    text.value = const TextEditingValue(text: 'hello cortex');
    await tester.pumpAndSettle();
    expect(tester.getRect(fieldFinder).width, closeTo(expanded.width, 0.5));
    text.value = const TextEditingValue(text: '');
    await tester.pumpAndSettle();

    // An empty field still expands for a running dictation wave —
    // bounded pumps, the waveform owns an endless ticker.
    input.setVoiceRecording(true);
    await tester.pump(); // mounts the dictation frame; starts forward() post-frame
    await tester.pump(); // the expand ticker's first frame, still zero elapsed
    await tester
        .pump(const Duration(milliseconds: 300)); // carries the morph to its end
    expect(tester.getRect(fieldFinder).width, closeTo(expanded.width, 0.5));

    // Dictation ends with nothing in the field: back to the resting pill.
    input.setVoiceRecording(false);
    await tester.pumpAndSettle();
    expect(tester.getRect(fieldFinder).width, closeTo(collapsed.width, 0.5));
    expect(tester.takeException(), isNull);
  });

  // Regression: the attachment strip reveals on fade + motion together (one
  // quicker 200ms clock), and scroll metrics control its edges so a long
  // strip dissolves into the background instead of looking cut off.
  testWidgets('attachment strip reveals with fade, motion and edge fogs',
      (tester) async {
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    // The visible strip is the reveal box itself: SizeTransition clips its
    // child, so the child's own rect stays at full height mid-flight while
    // this box truly reflects what is on screen.
    final stripBox = find.byKey(const ValueKey('attachment_strip_reveal'));
    // Empty strip: fully collapsed.
    expect(tester.getRect(stripBox).height, 0.0);

    // The provider only needs a path to book-keep the slot; the preview
    // paints its fallback shell immediately and the image bytes never
    // load in the test VM (fake-async), which none of the geometry below
    // cares about. Creating real bytes would need `tester.runAsync`, and
    // plain `File.writeAsBytes` would deadlock the fake clock.
    input.addAttachment(
        File('${Directory.systemTemp.path}/cortex_attachment_test.png'),
        isImage: true);
    await tester.pump(); // the reveal clock starts
    // Mid-flight: the strip is growing AND dissolving in at once.
    await tester.pump(const Duration(milliseconds: 100));
    final stripFade = find.byKey(const ValueKey('attachment_strip_fade'));
    expect(stripFade, findsOneWidget);
    final halfIn = tester.widget<FadeTransition>(stripFade).opacity.value;
    expect(halfIn, greaterThan(0.0));
    expect(halfIn, lessThan(1.0));
    final midHeight = tester.getRect(stripBox).height;
    expect(midHeight, greaterThan(0.0));

    // Settled: fully grown, fully opaque, without fog when the content fits.
    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(stripFade).opacity.value, 1.0);
    final strip = tester.getRect(stripBox);
    expect(strip.height, greaterThan(midHeight));
    final stripFog = find.descendant(of: stripBox, matching: find.byType(ScrollFogHorizontal));
    final fog = tester.widget<ScrollFogHorizontal>(stripFog);
    expect(fog.scrollController.position.maxScrollExtent, 0);
    expect(fog.startFogWidth, 24);
    expect(fog.endFogWidth, 24);
    expect(tester.getRect(stripFog).width, closeTo(strip.width, .5));

    // Removing the last attachment collapses the strip back out.
    input.removeAttachmentAt(0);
    await tester.pumpAndSettle();
    expect(tester.getRect(stripBox).height, 0.0);
    expect(tester.widget<FadeTransition>(stripFade).opacity.value, 0.0);
    expect(tester.takeException(), isNull);
  });

  // Regression: the banner must fade in and out in lockstep with its slide —
  // one clock, two effects — so it glides up while dissolving in and glides
  // down while dissolving out, on the quicker 200ms ride.
  testWidgets('edit banner fades in and out with its slide', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AnimationController(
        vsync: tester, duration: const Duration(milliseconds: 200));
    addTearDown(controller.dispose);
    final sizeFactor =
        CurvedAnimation(parent: controller, curve: Curves.easeOut);
    final slide = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));
    final fade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: controller, curve: Curves.easeOut));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SizeTransition(
            sizeFactor: sizeFactor,
            axis: Axis.vertical,
            child: EditPanelWidget(
              slideAnimation: slide,
              fadeAnimation: fade,
              onCancel: () {},
            ),
          ),
        ),
      ),
    ));

    // The banner's own fade — keyed so the dismissed FadeTransitions hidden
    // deeper inside LiquidGlassPanel can't shadow it in finder order.
    final bannerFade = find.byKey(const ValueKey('edit_banner_fade'));

    // Halfway in: the banner is riding up AND dissolving in at once.
    controller.forward();
    await tester.pump(); // the ticker's first tick lands with zero elapsed
    await tester.pump(const Duration(milliseconds: 100));
    final halfIn = tester.widget<FadeTransition>(bannerFade).opacity.value;
    expect(halfIn, greaterThan(0.0));
    expect(halfIn, lessThan(1.0));
    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(bannerFade).opacity.value, 1.0);

    // Halfway out: still dissolving, never blinking off.
    controller.reverse();
    await tester.pump(); // same: the reverse ride starts at zero elapsed
    await tester.pump(const Duration(milliseconds: 100));
    final halfOut = tester.widget<FadeTransition>(bannerFade).opacity.value;
    expect(halfOut, greaterThan(0.0));
    expect(halfOut, lessThan(1.0));
    await tester.pumpAndSettle();
    expect(tester.widget<FadeTransition>(bannerFade).opacity.value, 0.0);
    expect(tester.takeException(), isNull);
  });
}
