import 'package:cortex/settings/preferences.dart';

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'app.dart' show InvertedColor;
import 'theme.dart';

/// Axon's profile/search surface. Outlines remain opt-in.
abstract final class CortexGlass {
  static Color get ink => AppColors.primaryColor.inverted;
  static Color get fill {
    // The translucent layer needs to stay distinct after compositing on white.
    if (AppColors.currentTheme == 'light' && !Pref.contrast.enabled) {
      return const Color(0xB8EAEDF3);
    }
    return Color.alphaBlend(
      ink.withValues(alpha: Pref.contrast.enabled ? .125 : .065),
      AppColors.background,
    ).withValues(alpha: .72);
  }

  static Color get panel => Color.alphaBlend(fill, AppColors.background);
  static Color get raised =>
      Color.alphaBlend(ink.withValues(alpha: .065), panel);
  static Color get line =>
      ink.withValues(alpha: Pref.contrast.enabled ? .46 : .12);
  static Color get dialog => Color.alphaBlend(
    fill,
    AppColors.background,
  ).withValues(alpha: Pref.contrast.enabled ? 1 : .94);
  static RoundedRectangleBorder get shape => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(26),
    side: BorderSide(color: line),
  );
  static BoxDecoration get decoration => BoxDecoration(
    color: dialog,
    borderRadius: BorderRadius.circular(26),
    border: Border.all(color: line),
  );
  static ImageFilter get blur => ImageFilter.blur(sigmaX: 16, sigmaY: 16);
}

class GlassClip extends StatelessWidget {
  const GlassClip({super.key, required this.radius, required this.child,this.enabled=true});
 final bool enabled;
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: radius,
    child: BackdropFilter(
      enabled:enabled,      filter: CortexGlass.blur,
      blendMode: BlendMode.srcOver,
      child: child,
    ),
  );
}

class GlassSearchSurface extends StatelessWidget {
  const GlassSearchSurface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(30);
    return GlassClip(
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).inputDecorationTheme.fillColor ?? CortexGlass.fill,
          borderRadius: radius,
          border: Border.all(color: CortexGlass.line),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
