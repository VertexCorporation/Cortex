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
    final sigma = 30.0 * progress;
    final offset = MediaQuery.disableAnimationsOf(context)
        ? 0.0
        : -28.0 * (1 - progress);
    return ClipRect(
      child: BackdropFilter(
        enabled: progress > 0,
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Opacity(
          opacity: Curves.easeInOut.transform(progress),
          child: Transform.translate(
            offset: Offset(offset, 0),
            child: child,
          ),
        ),
      ),
    );
  }
}
