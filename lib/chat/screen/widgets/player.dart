import 'package:cortex/chat/screen/widgets/playback_slider.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/chat/services/tts.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class TtsPlayerOverlay extends StatefulWidget {
  const TtsPlayerOverlay({super.key});
  @override
  State<TtsPlayerOverlay> createState() => _TtsPlayerOverlayState();
}

class _TtsPlayerOverlayState extends State<TtsPlayerOverlay> {
  final service = TtsService();
  double? preview;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final radius = BorderRadius.circular(26);
    AppColors.watch(context);
    final ink = CortexGlass.ink;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final playing = service.state == TtsState.playing;
        final hidden = service.currentText.isEmpty;
        final value = (preview ?? service.progress).clamp(0.0, 1.0);
        return IgnorePointer(
          ignoring: hidden,
          child: AnimatedSize(
            alignment: Alignment.topCenter,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 190),
            child: AnimatedSwitcher(
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, -.45),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 190),
              child: hidden
                  ? const SizedBox.shrink()
                  : SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: GlassClip(
                          radius: radius,
                          child: Material(
                            color: CortexGlass.panel.withValues(alpha: .82),
                            shape: CortexGlass.shape,
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: playing ? l.pauseSpeech : l.resume,
                                  onPressed: playing
                                      ? service.pause
                                      : service.state == TtsState.paused
                                      ? service.resume
                                      : () => service.seek(0),
                                  icon: AnimatedSwitcher(
                                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:180),
                                    child: VertexIcon(
                                    playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    key:ValueKey(playing),color: ink,
                                  )),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 4,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 5,
                                      ),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                            overlayRadius: 14,
                                          ),
                                    ),
                                    child: PlaybackSlider(
                                      playing: playing,
                                      seeking: preview != null,
                                      unitsPerSecond: service.progressRate,
                                      value: value,
                                      activeColor: AppColors.action,
                                      inactiveColor: CortexGlass.line,
                                      onChanged: (v) =>
                                          setState(() => preview = v),
                                      onChangeEnd: (v) {
                                        service.seek(v).whenComplete(() {
                                          if (mounted && preview == v) {
                                            setState(() => preview = null);
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: l.stop,
                                  onPressed: () {
                                    preview = null;
                                    service.stop();
                                  },
                                  icon: SvgPicture.asset(
                                    'assets/icons/stop.svg',
                                    width: 19,
                                    height: 19,
                                    colorFilter: ColorFilter.mode(
                                      ink,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}
