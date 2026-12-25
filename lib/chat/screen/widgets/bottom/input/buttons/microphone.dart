part of '../buttons.dart';

// -----------------------------------------------------------------------------
// HELPER: Standard Circular Tool Button (Ripple + Haptics)
// -----------------------------------------------------------------------------
class _ToolCircleButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  final double size;
  final bool showBorder;

  const _ToolCircleButton({
    required this.onTap,
    required this.child,
    this.size = 36.0,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: showBorder ? CortexGlass.panel : Colors.transparent,
        shape: CircleBorder(
          side: showBorder
              ? BorderSide(color: AppColors.border)
              : BorderSide.none,
        ),
        child: Ink(
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              CortexHaptics.lightImpact();
              onTap?.call();
            },
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// MIC BUTTON — Extracted from ActionButtonWidget for use in the central zone
// -----------------------------------------------------------------------------
class MicButton extends StatelessWidget {
  final TextEditingController controller;
  final bool isSending;
  final double? recordingProgress;

  const MicButton({
    super.key,
    required this.controller,
    required this.isSending,
    this.recordingProgress,
  });

  @override
  Widget build(BuildContext context) {
    final speechService = context.watch<SpeechService>();
    final inputProvider = context.watch<InputProvider>();

    // Voice Mode owns the microphone — the dictation mic disappears from the
    // composer while a voice session is live (its slot is right where the
    // compact orb's composer controls live).
    if (inputProvider.isVoiceModeActive) {
      return const SizedBox.shrink(key: ValueKey('mic_voice_mode_hidden'));
    }

    final bool isDeviceSupported = speechService.isDeviceSupported;
    final bool isRecording = inputProvider.isVoiceRecording;

    bool showMic =
        isDeviceSupported &&
        !isSending &&
        (recordingProgress != null || !isRecording);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final double buttonSize = (screenWidth * 0.086).clamp(32.0, 38.0);

    // The microphone is a permanent inside-the-capsule control: plain icon,
    // ripple and haptics only — never a bordered bubble.
    final mic = _ToolCircleButton(
      showBorder: false,
      size: buttonSize,
      onTap: () async {
        final localeCode = context
            .read<ChatSessionProvider>()
            .getLocale()
            .languageCode;
        final currentText = controller.text;

        inputProvider.setVoiceRecording(true);

        // Ordinary prompt dictation runs on the device's NATIVE recognizer
        // only (SpeechOwner.dictation): effectively unlimited, inexpensive,
        // never a paid remote speech session, and locale-mapped from the
        // application language with an English fallback. The remote
        // providers are reserved for Voice Mode and Flow Mode.
        final started = await speechService.startListening(
          locale: localeCode,
          owner: SpeechOwner.dictation,
          onResult: (String text) {
            String spacer =
                (currentText.isNotEmpty && !currentText.endsWith(' '))
                ? ' '
                : '';
            if (currentText.isEmpty) spacer = '';
            controller.text = "$currentText$spacer$text";
            controller.selection = TextSelection.fromPosition(
              TextPosition(offset: controller.text.length),
            );
          },
        );
        if (!started) {
          inputProvider.setVoiceRecording(false);
        } else {
          VoiceInteractionSounds.listeningReady();
        }
      },
      child: SvgPicture.asset(
        'assets/icons/microphone.svg',
        width: CortexDesign.icon,
        height: CortexDesign.icon,
        colorFilter: ColorFilter.mode(
          AppColors.primaryColor.inverted,
          BlendMode.srcIn,
        ),
      ),
    );

    final micVisibility =
        1 -
        const Interval(
          0,
          0.4,
          curve: Curves.easeOut,
        ).transform(recordingProgress ?? 0);
    // While dictation runs the mic stays visible but is locked and dimmed
    // like the "+", leaving Stop as the only exit from the session.
    final double micOpacity = isRecording ? micVisibility * 0.4 : micVisibility;

    if (recordingProgress != null) {
      return IgnorePointer(
        ignoring: isRecording || recordingProgress! > 0,
        child: ClipRect(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: micVisibility,
            child: Opacity(opacity: micOpacity, child: mic),
          ),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: CortexMotion.of(context, CortexMotion.crossFade),
      reverseDuration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutQuad,
      switchOutCurve: Curves.easeInQuad,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              return ClipRect(
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: animation.value,
                  child: child,
                ),
              );
            },
            child: child,
          ),
        );
      },
      child: showMic ? mic : const SizedBox.shrink(key: ValueKey('mic_hidden')),
    );
  }
}
