import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'app.dart' show InvertedColor;
import 'theme.dart';

/// Axon's profile/search surface. Outlines remain opt-in.
abstract final class CortexGlass {
  static Color get ink => AppColors.primaryColor.inverted;
  static Color get fill => Color.alphaBlend(
        ink.withValues(alpha: 0.065),
        AppColors.currentTheme == 'light' ? Colors.white : AppColors.background,
      ).withValues(alpha: 0.72);
  static Color get line => ink.withValues(alpha: 0.12);
  static ImageFilter get blur => ImageFilter.blur(sigmaX: 16, sigmaY: 16);
}

class GlassClip extends StatelessWidget {
  const GlassClip({super.key, required this.radius, required this.child});
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: CortexGlass.blur,
          blendMode: BlendMode.src,
          child: child,
        ),
      );
}
