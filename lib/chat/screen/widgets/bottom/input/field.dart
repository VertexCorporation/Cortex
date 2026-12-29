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

  /// Whether the composer is in the expanded capsule state. Selects which
  /// of the two semantic placeholder labels the field shows — the same
  /// state that drives the capsule morph, so label and geometry move
  /// together.
  final bool isComposerExpanded;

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
    this.isComposerExpanded = false,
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
            // Keep long labels inside the field while centering short labels.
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
            final centerInset = (constraints.maxWidth - 2 * horizontalPadding - probe.width)
                .clamp(0.0, InputFieldState.buttonSizeFor(screenWidth) + InputFieldState.buttonGap);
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

            return EdgeFog(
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
                minLines: 1,
                maxLines: 7,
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
                  // Center the idle label and keep the active hint at the caret.
                  hint: showHintText
                      ? _ComposerHint(
                          centerInset: centerInset,
                          short: localizations.messageHintShort,
                          full: localizations.messageHint,
                          expanded: isComposerExpanded,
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
            );
          },
        ),
      ),
    );
  }
}

/// The idle label is centered in the capsule. The active label follows
/// the editable text origin, including in right-to-left locales.
class _ComposerHint extends StatefulWidget {
  const _ComposerHint({
    required this.centerInset,
    required this.short,
    required this.full,
    required this.expanded,
    required this.fontSize,
    required this.color,
  });

  final double centerInset;
  final String short;
  final String full;
  final bool expanded;
  final double fontSize;
  final Color color;

  @override
  State<_ComposerHint> createState() => _ComposerHintState();
}

class _ComposerHintState extends State<_ComposerHint> {
  // Monotonic arrival counter: every label change produces a brand-new
  // key, so a rapid expand→collapse→expand can never collide with a
  // previous child that is still fading out (the duplicate-key crash that
  // destabilised the whole composer), while label-preserving rebuilds —
  // the morph's animation ticks — keep the same key and never restart
  // the fade.
  int _generation = 0;

  String get _label => widget.expanded ? widget.full : widget.short;

  @override
  void didUpdateWidget(_ComposerHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String oldLabel = oldWidget.expanded
        ? oldWidget.full
        : oldWidget.short;
    if (_label != oldLabel) _generation++;
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      color: widget.color,
      fontSize: widget.fontSize,
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
        return Stack(
          alignment: AlignmentDirectional.centerStart,
          children: <Widget>[...previousChildren, ?currentChild],
        );
      },
      child: Align(
        key: ValueKey<int>(_generation),
        alignment: widget.expanded ? AlignmentDirectional.centerStart : Alignment.center,
        heightFactor: 1,
        child: Padding(
          // One additional button on the right shifts the slot left.
          padding: EdgeInsets.only(left: widget.expanded ? 0 : widget.centerInset),
          child: Text(_label, style: style, maxLines: 1, softWrap: false),
        ),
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
