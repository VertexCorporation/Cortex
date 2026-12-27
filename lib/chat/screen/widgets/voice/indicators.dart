part of '../voice.dart';

class _VoiceStatusIndicator extends StatelessWidget {
  const _VoiceStatusIndicator({
    required this.state,
    required this.voiceLimitReached,
  });

  final VoiceState state;
  final bool voiceLimitReached;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = switch (state) {
      VoiceState.connecting => l10n.voiceConnecting,
      VoiceState.listening => l10n.listening,
      VoiceState.processing => l10n.thinking,
      VoiceState.speaking => l10n.voiceSpeaking,
      VoiceState.failed =>
        voiceLimitReached ? l10n.voiceDailyLimitReached : l10n.voiceUnavailable,
      VoiceState.idle => '',
    };
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: label,
      child: state != VoiceState.failed
          ? const SizedBox(width: 1, height: 1)
          : Container(
              key: const ValueKey('voice_live_status'),
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xF7090909),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF2C2C2C)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VertexIcon(Icons.mic_off_rounded, size: 17, color: Colors.white),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(label, style: const TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
    );
  }
}
