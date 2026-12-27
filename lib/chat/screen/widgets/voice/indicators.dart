part of '../voice.dart';

/// A clear, live status for the shared iOS/Android voice surface. The meter
/// listens directly to the orb's smoothed microphone/output envelope, so it
/// animates without rebuilding the rest of the chat screen.
class _VoiceStatusIndicator extends StatelessWidget {
  const _VoiceStatusIndicator({
    required this.controller,
    required this.state,
    required this.voiceLimitReached,
  });

  final VoiceOrbController controller;
  final VoiceState state;
  final bool voiceLimitReached;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (state == VoiceState.connecting) return const SizedBox.shrink();
    final label = switch (state) {
      VoiceState.connecting => l10n.voiceConnecting,
      VoiceState.listening => l10n.listening,
      VoiceState.processing => l10n.thinking,
      VoiceState.speaking => l10n.voiceSpeaking,
      VoiceState.failed =>
        voiceLimitReached ? l10n.voiceDailyLimitReached : l10n.voiceUnavailable,
      VoiceState.idle => '',
    };
    // The voice capsule is deliberately pure Cortex monochrome in every
    // theme: black glass, white content, neutral border. The liquid orb can
    // remain expressive without making the controls look like a foreign UI.
    const foreground = Color(0xFFF4F4F4);
    const capsuleBackground = Color(0xFF090909);
    const capsuleBorder = Color(0xFF2C2C2C);

    return Semantics(
      container: true,
      excludeSemantics: true,
      liveRegion: true,
      label: label,
      child: ConstrainedBox(
        key: const ValueKey('voice_live_status'),
        constraints: BoxConstraints(
          maxWidth: math.max(0.0, MediaQuery.sizeOf(context).width - 24),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(
            color: capsuleBackground.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: capsuleBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxLabelWidth = math.max(48.0, constraints.maxWidth - 90);
              final icon = state == VoiceState.listening
                  ? VertexIcon(Icons.mic_rounded, size: 17, color: foreground)
                  : state == VoiceState.speaking
                  ? VertexIcon(Icons.volume_up_rounded, size: 17, color: foreground)
                  : SizedBox(
                      width: 17,
                      height: 17,
                      child: state == VoiceState.failed
                          ? VertexIcon(
                              Icons.mic_off_rounded,
                              size: 17,
                              color: foreground,
                            )
                          : ActionShimmer(color: foreground),
                    );
              return Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:180),
                        child:KeyedSubtree(key:ValueKey(state),child:icon),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxLabelWidth),
                        child: Text(
                          label,
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.fade,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                  _VoiceActivityBars(controller: controller, color: foreground),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VoiceActivityBars extends StatelessWidget {
  const _VoiceActivityBars({required this.controller, required this.color});

  final VoiceOrbController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('voice_activity_bars'),
      width: 42,
      height: 20,
      child: CustomPaint(painter: _VoiceActivityPainter(controller, color)),
    );
  }
}

class _VoiceActivityPainter extends CustomPainter {
  _VoiceActivityPainter(this.controller, this.color)
    : super(repaint: controller);

  final VoiceOrbController controller;
  final Color color;
  static const _weights = [0.50, 0.76, 1.0, 0.76, 0.50];

  @override
  void paint(Canvas canvas, Size size) {
    final phase = controller.phase;
    final envelope = switch (phase) {
      VoiceOrbPhase.listening || VoiceOrbPhase.flow => controller.micSmooth,
      VoiceOrbPhase.speaking => controller.ttsSmooth,
      _ => 0.0,
    }.clamp(0.0, 1.0);
    final active =
        phase == VoiceOrbPhase.listening ||
        phase == VoiceOrbPhase.flow ||
        phase == VoiceOrbPhase.speaking;
    final paint = Paint()
      ..color = color.withValues(alpha: active ? 0.9 : 0.42)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final gap = 5.5;
    final barWidth = 2.4;
    final totalWidth = _weights.length * barWidth + (_weights.length - 1) * gap;
    final startX = (size.width - totalWidth) / 2 + barWidth / 2;

    for (var i = 0; i < _weights.length; i++) {
      final idleWave = 0.5 + 0.5 * math.sin(controller.timeSec * 5 + i * 0.9);
      final base = active ? 3.5 + idleWave * 2.5 : 3.5;
      final height = (base + envelope * 11 * _weights[i]).clamp(3.5, 17.0);
      final x = startX + i * (barWidth + gap);
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceActivityPainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.color != color;
}
