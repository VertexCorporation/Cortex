part of '../voice.dart';

extension _VoiceSessionOverlayStateOrb on _VoiceSessionOverlayState {
  void _toggleFullscreen() {
    CortexHaptics.lightImpact();
    final voice = context.read<VoiceService>();
    final user = context.read<UserProvider?>();
    if (voiceAllowanceExhausted(voice, user)) {
      // Tier-correct routing: Free → Plus, Plus → Pro, Pro → Ultra. An
      // Ultra user is already at the top — openVoiceUpgrade no-ops and the
      // tap stays on the exhausted orb instead of re-selling their own
      // plan.
      openVoiceUpgrade(
        tier: user?.subscription.effectiveTier ?? SubscriptionTier.free,
      );
      return;
    }
    if (voice.state == VoiceState.failed) {
      // The failed orb is the retry affordance: tapping it reopens the
      // session (no separate center microphone button exists in V2).
      voice.startListening(context: context);
      return;
    }
    final input = context.read<InputProvider>();
    final goingFullscreen = !input.isVoiceOverlayExpanded;
    if (goingFullscreen) {
      _expandController.forward();
      input.setVoiceOverlayExpanded(true);
    } else {
      _expandController.reverse();
      input.setVoiceOverlayExpanded(false);
    }
  }

  /// Maps the voice session state onto the orb's visual phase + palette.
  /// Controller setters are idempotent and do not notify, so calling them
  /// from build is cheap; the palette glide happens on the controller's
  /// own ticker.
  void _syncOrbInputs(VoiceService voiceService) {
    final state = voiceService.state;
    final isFlow = voiceService.isFlowActive;

    VoiceOrbPhase phase;
    var intensity = 1.0;
    var multicolor = 0.0;

    if (isFlow) {
      // Flow: the AI-to-AI loop. The active model identity recolors the
      // BASE INTERNAL palette — the soft liquid-sphere style itself never
      // changes, so the orb is never a flat red/blue/green/yellow disc
      // (see flowAgentPalettes; active-model transitions glide through
      // the controller's interpolation).
      final palettes = flowAgentPalettes();
      final agent = voiceService.currentFlowAgentIndex.clamp(
        0,
        palettes.length - 1,
      );
      final activeColor = palettes[agent];
      _orb.setPalette(
        primary: activeColor,
        secondary: voicePastelLavender,
        accent: voicePastelBlushPink,
      );
      switch (state) {
        case VoiceState.listening:
          // Flow's listening window is the interruption slot: translucent,
          // multicolor, alive — but never a plain "listening" look.
          phase = VoiceOrbPhase.flow;
          multicolor = 1.0;
          intensity = 0.9;
          _orb.setPalette(
            primary: FlowParticipant.blue.color,
            secondary: Color.lerp(
              FlowParticipant.red.color,
              FlowParticipant.yellow.color,
              0.5,
            )!,
            accent: FlowParticipant.green.color,
          );
        case VoiceState.processing:
          phase = VoiceOrbPhase.flow;
          intensity = 0.85;
        case VoiceState.speaking:
          phase = VoiceOrbPhase.speaking;
        case VoiceState.connecting:
          phase = VoiceOrbPhase.connecting;
          intensity = 0.16;
        case VoiceState.failed:
          phase = VoiceOrbPhase.subdued;
          intensity = 0.35;
        case VoiceState.idle:
          phase = VoiceOrbPhase.subdued;
          intensity = 0.5;
      }
    } else {
      // The reference look: a soft pastel liquid sphere — lavender, powder
      // blue and blush pink fields blending inside the sealed circle.
      _orb.setPalette(
        primary: voicePastelLavender,
        secondary: voicePastelPowderBlue,
        accent: voicePastelBlushPink,
      );
      switch (state) {
        case VoiceState.listening:
          phase = VoiceOrbPhase.listening;
        case VoiceState.processing:
          phase = VoiceOrbPhase.thinking;
          intensity = 0.85;
        case VoiceState.speaking:
          phase = VoiceOrbPhase.speaking;
        case VoiceState.connecting:
          phase = VoiceOrbPhase.connecting;
          intensity = 0.45;
        case VoiceState.failed:
          phase = VoiceOrbPhase.subdued;
          intensity = 0.35;
        case VoiceState.idle:
          phase = VoiceOrbPhase.subdued;
          intensity = 0.5;
      }
    }

    if (phase == VoiceOrbPhase.connecting) {
      // Keep the startup orb recognizably Cortex while it wakes, but strongly
      // desaturate it and avoid implying that the microphone is ready.
      _orb.setPalette(
        primary: Color.lerp(voicePastelLavender, AppColors.border, 0.68)!,
        secondary: Color.lerp(voicePastelPowderBlue, AppColors.border, 0.68)!,
        accent: Color.lerp(voicePastelBlushPink, AppColors.border, 0.72)!,
      );
    }

    if (voiceAllowanceExhausted(voiceService, context.read<UserProvider?>())) {
      _orb.setPalette(
        primary: const Color(0xFFAB7BE3),
        secondary: const Color(0xFFC3A0ED),
        accent: const Color(0xFFD8B5F2),
      );
      phase = VoiceOrbPhase.subdued;
      intensity = 1.0;
      multicolor = 0.0;
    }
    _orb.setPhase(phase);
    _orb.setIntensity(intensity);
    _orb.setMulticolor(multicolor);
  }
}
