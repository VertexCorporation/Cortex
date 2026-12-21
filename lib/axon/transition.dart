import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// The blur stays fixed over the entire conversation during a swipe.
/// Both layers follow the same progress so reversing a drag never jumps.
class AxonTransition extends StatelessWidget {
  const AxonTransition({
    super.key,
    required this.progress,
    required this.child,
  });

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final blur = reduced ? 0.0 : 8 * (1 - progress);
    return ClipRect(
      child: BackdropFilter(
        enabled: progress > 0,
        filter: ImageFilter.blur(sigmaX: 18 * progress, sigmaY: 18 * progress),
        child: Opacity(
          opacity: Curves.easeInOut.transform(progress),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) {
              final width = reduced ? 0.0 : (1 - progress) * .54;
              return LinearGradient(
                colors: [
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: progress * progress),
                  Colors.white.withValues(
                    alpha: reduced
                        ? 1
                        : progress * progress * progress * progress,
                  ),
                ],
                stops: [0, 1 - width, 1 - width * .42, 1],
              ).createShader(bounds);
            },
            child: FractionalTranslation(
              translation: Offset(reduced ? 0 : -.38 * (1 - progress), 0),
              child: ImageFiltered(
                enabled: blur > .1 && progress > 0,
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: AxonProgress(
                  value: reduced ? 1 : progress,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AxonProgress extends InheritedWidget {
  const AxonProgress({super.key, required this.value, required super.child});
  final double value;
  @override
  bool updateShouldNotify(AxonProgress oldWidget) => oldWidget.value != value;
}

/// The footer resolves a little later than the shortcuts, even on drag reversal.
class AxonFooterAction extends StatelessWidget {
  const AxonFooterAction({super.key, required this.child, this.delay = .42});
  final Widget child;
  final double delay;
  @override
  Widget build(BuildContext context) {
    final p =
        context.dependOnInheritedWidgetOfExactType<AxonProgress>()?.value ?? 1;
    final t = Interval(delay, 1, curve: Curves.easeOut).transform(p);
    final sigma = (1 - t) * 4;
    return IgnorePointer(
      ignoring: t < .55,
      child: Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: ImageFiltered(
            enabled: t > 0 && t < .99,
            imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: child,
          ),
        ),
      ),
    );
  }
}
