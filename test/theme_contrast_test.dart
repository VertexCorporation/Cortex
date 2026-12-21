import 'package:cortex/glass.dart';
import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color ink, Color surface) {
  final a = Color.alphaBlend(ink, surface).computeLuminance() + .05;
  final b = surface.computeLuminance() + .05;
  return a > b ? a / b : b / a;
}

void main() {
  for (final name in AppColors.themeDefinitions.keys) {
    test('$name keeps secondary text readable on common surfaces', () {
      final previous = AppColors.currentTheme;
      addTearDown(() => AppColors.currentTheme = previous);
      AppColors.currentTheme = name;
      final surfaces = [
        AppColors.background,
        AppColors.secondaryColor,
        AppColors.quaternaryColor,
        CortexGlass.panel,
        CortexGlass.raised,
      ];
      for (final surface in surfaces) {
        for (final ink in [AppColors.tertiaryColor, AppColors.quinaryColor]) {
          expect(
            contrast(ink, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$ink on $surface',
          );
        }
      }
    });
  }

  test('light cards remain distinct after blending on white', () {
    final previous = AppColors.currentTheme;
    addTearDown(() => AppColors.currentTheme = previous);
    AppColors.currentTheme = 'light';
    expect(AppColors.background, Colors.white);
    for (final card in [CortexGlass.fill, AppColors.secondaryColor]) {
      expect(
        contrast(card, AppColors.background),
        inInclusiveRange(1.10, 1.20),
      );
    }
  });
}
