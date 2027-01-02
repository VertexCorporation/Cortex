part of 'input.dart';

class _TextFieldSection extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ScrollController scroll;
  final AppLocalizations localizations;
  final double screenWidth;
  final bool isTablet;
  final VoidCallback onEnterPressed;
  final bool showHintText;
  final double expansion;

  /// Whether the composer is in the expanded capsule state. Selects which
  /// of the two semantic placeholder labels the field shows — the same
  /// state that drives the capsule morph, so label and geometry move
  /// together.
  final bool isComposerExpanded;
  final double progress;

  /// Whether dictation is covering the field with the live waveform. The
  /// placeholder — and therefore its overflow fog — is not on stage then.
  final bool isDictating;

  /// Voice Mode owns the input path: the field is read-only and cannot take
  /// focus for the whole voice session, so the keyboard can never open over
  /// the orb.
  final bool isVoiceLocked;

  const _TextFieldSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.scroll,
    required this.localizations,
    required this.screenWidth,
    required this.isTablet,
    required this.onEnterPressed,
    this.showHintText = true,
    this.expansion = 0,
    this.isComposerExpanded = false,
    this.progress = 0,
    this.isDictating = false,
    this.isVoiceLocked = false,
  });

  @override
  Widget build(BuildContext context) {
    final double fontSize = isTablet ? screenWidth * 0.025 : screenWidth * 0.04;
    const double verticalPadding = 8.0;
    const double horizontalPadding = 4.0;
    final String hintLabel = isComposerExpanded
        ? localizations.messageHint
        : localizations.messageHintShort;

    PreferenceScope.watch(context);
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (!Pref.enter.enabled || isVoiceLocked || isDictating ||
            !controller.value.composing.isCollapsed ||
            (event.logicalKey != LogicalKeyboardKey.enter &&
             event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) {
          if (HardwareKeyboard.instance.isShiftPressed) {
            final value = controller.value;
            final selection = value.selection;
            if (selection.isValid && (!selection.isCollapsed ||
                value.text.characters.length < 4000)) {
              controller.value = value.replaced(selection, '\n');
            }
          } else {
            onEnterPressed();
          }
        }
        return KeyEventResult.handled;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Keep long labels inside the field.
            final TextPainter probe = TextPainter(
              text: TextSpan(
                text: hintLabel,
                style: TextStyle(color: Colors.grey[600], fontSize: fontSize),
              ),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            final bool labelOverflows =
                probe.width > constraints.maxWidth - 2 * horizontalPadding + 2.0;
            probe.dispose();

            // The fog belongs to the placeholder state alone: it lifts as soon
            // as the user types (the decorator swaps the hint out) and stands
            // down while dictation covers the slot with the waveform. Its
            // strips are painted, pointer-transparent and hard-clipped to the
            // field's box, so hit-testing, the caret and the composer geometry
            // are untouched.
            final bool showFog =
                labelOverflows &&
                showHintText &&
                controller.text.isEmpty &&
                !isDictating;

            // The parent Flex already subtracted the live attachment strip,
            // edit banner, plugin suggestions, keyboard and toolbar.
            double? height;
            if (expansion > 0 && constraints.hasBoundedHeight) {
              final maximum = constraints.maxHeight;
              height = maximum;
              if (expansion < 1) {
                final width = constraints.maxWidth - 2 * horizontalPadding -
                    fontSize * .04 - 1;
                final lines = TextPainter(
                  text: TextSpan(
                    text: controller.text.isEmpty ? ' ' : controller.text,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontSize: fontSize),
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  locale: Localizations.maybeLocaleOf(context),
                  maxLines: 6,
                )..layout(maxWidth: width < 1 ? 1 : width);
                final compact = (lines.height + verticalPadding * 2).clamp(0.0, maximum);
                lines.dispose();
                height = lerpDouble(compact, maximum, expansion);
              }
            }
            return SizedBox(
              height: height,
              width: constraints.maxWidth,
              // Tight dimensions let the editor controller own every preview
              // frame. Only natural line-height changes use implicit sizing.
              child: AnimatedSize(
                duration: const Duration(milliseconds: 150),
                alignment: Alignment.bottomCenter,
                curve: Curves.easeOutCubic,
                child: EdgeFog(
                  showStart: false,
                  showEnd: showFog,
                  endFogWidth: fontSize * 0.75,
                  child: ScrollFog(
                    scrollController: scroll,
                    topFogHeight: fontSize,
                    bottomFogHeight: fontSize,
                    scrollThreshold: .5,
                    child: TextField(
                      scrollController: scroll,
                      key: const ValueKey('chat_input_field'),
                      focusNode: focusNode,
                      onTapOutside: (_) => focusNode.unfocus(),
                      cursorColor: AppColors.action,
                      controller: controller,
                      // The caret stroke is a dynamic fraction of the field's responsive
                      // font size — never a fixed pixel width. The hairline, plus the
                      // framework's own caret anchoring, stays inside the first glyph's
                      // natural left side bearing, so the blinking bar reads as sitting
                      // immediately before the hint/typed glyph instead of painting over
                      // its ink.
                      cursorWidth: fontSize * 0.04,
                      cursorRadius: Radius.circular(fontSize * 0.02),
                      maxLength: 4000,
                      expands: height != null,
                      textAlignVertical: TextAlignVertical.top,
                      minLines: height == null ? 1 : null,
                      maxLines: height == null ? 6 : null,
                      keyboardType: TextInputType.multiline,
                      textInputAction: Pref.enter.enabled
                          ? TextInputAction.send : TextInputAction.newline,
                      // Voice Mode: the session owns the input path — read-only and
                      // focus-immune for the whole voice session so the IME can never
                      // reopen over the orb experience.
                      readOnly: isVoiceLocked,
                      canRequestFocus: !isVoiceLocked,
                      decoration: InputDecoration(
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: verticalPadding,
                          horizontal: horizontalPadding,
                        ),
                        // Keep both labels aligned with the caret.
                        hint: showHintText
                            ? _ComposerHint(
                                short: localizations.messageHintShort,
                                full: localizations.messageHint,
                                progress: progress,
                                fontSize: fontSize,
                                color: Colors.grey[600]!,
                              )
                            : null,
                        hintStyle: TextStyle(
                          color: Colors.grey[600],
                          fontSize: fontSize,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        counterText: '',
                      ),
                      style: TextStyle(
                        color: AppColors.primaryColor.inverted,
                        fontSize: fontSize,
                      ),
                      onSubmitted: (_) {
                        if (Pref.enter.enabled && !isDictating && !isVoiceLocked) onEnterPressed();
                      },
                  ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Follow the shared word using the same clock as the capsule. Measure the
/// shaped run (including bidi and text scaling), never character counts.
class _ComposerHint extends StatelessWidget {
  const _ComposerHint({
    required this.short,
    required this.full,
    required this.progress,
    required this.fontSize,
    required this.color,
  });
  final String short;
  final String full;
  final double progress;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.copyWith(color: color, fontSize: fontSize);
    Widget label(String text) => Text(text, style: style, maxLines: 1, softWrap: false);
    if (progress == 0) return label(short);
    if (progress == 1) return label(full);
    final direction = Directionality.of(context);
    final offset = full.toLowerCase().indexOf(short.toLowerCase());
    final painter = TextPainter(
      text: TextSpan(text: full, style: style),
      textDirection: direction,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final boxes = offset < 0 ? null : painter.getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: offset + short.length),
    );
    final double dx = boxes == null || boxes.isEmpty ? 0.0 : direction == TextDirection.rtl
        ? boxes.first.right - painter.width : boxes.first.left;
    painter.dispose();
    // Retire the moving label before the full line paints its own copy.
    final outgoing = 1 - const Interval(0, .62).transform(progress);
    final incoming = const Interval(.62, 1).transform(progress);
    return ExcludeSemantics(
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          FadeTransition(opacity: AlwaysStoppedAnimation(incoming), child: label(full)),
          Transform.translate(
            offset: Offset(dx * progress, 0),
            child: Opacity(opacity: outgoing, child: label(short)),
          ),
        ],
      ),
    );
  }
}

/// The dictation state of the input field: an opaque, capsule-colored sheet
/// carrying the live waveform. It covers the transcript-in-progress the way
/// the retired recording layout used to take over the whole bar, while the
/// composer around it keeps the expanded shape. The wave enters and exits
/// through the parent [AnimatedSwitcher]'s fade and undulates with the
/// detected sound level via [WaveformVisualizer]'s ticker, dissolving into
/// symmetric [EdgeFog] at both horizontal edges of the slot.
class _DictationWave extends StatelessWidget {
  const _DictationWave({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: CortexGlass.panel),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0),
        // Symmetric fog on both edges so the wave dissolves into the
        // sheet at the field's sides instead of ending abruptly. The
        // strips reuse the app's single fog recipe and the sheet's own
        // color, ignore pointers and stay clipped to the wave's box —
        // controls, geometry and hit-testing are untouched.
        child: EdgeFog(
          startFogWidth: 32.0,
          endFogWidth: 32.0,
          child: const WaveformVisualizer(
            origin: WaveOrigin.right,
            height: double.infinity,
          ),
        ),
      ),
    );
  }
}
