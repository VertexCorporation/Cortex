import 'package:cortex/theme.dart';
import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum FeatureLayout { action, attachment, generation }

class FeaturesSheetButton extends StatelessWidget {
  const FeaturesSheetButton({
    super.key,
    required this.title,
    required this.onTap,
    this.description,
    this.iconPath,
    this.iconData,
    this.isDisabled = false,
    this.isSelected = false,
    this.layout = FeatureLayout.action,
  }) : assert(iconPath != null || iconData != null);

  final String title;
  final String? description, iconPath;
  final IconData? iconData;
  final VoidCallback? onTap;
  final bool isDisabled, isSelected;
  final FeatureLayout layout;

  @override
  Widget build(BuildContext context) {
    final action = layout == FeatureLayout.action;
    final generation = layout == FeatureLayout.generation;
    final ink = CortexGlass.ink;
    final radius = BorderRadius.circular(
      generation
          ? 21
          : action
          ? 16
          : 40,
    );
    final size = generation ? 26.0 : 21.0;
    final icon = iconPath == null
        ? VertexIcon(iconData, color: ink, size: size)
        : SvgPicture.asset(
            iconPath!,
            width: size,
            height: size,
            colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
          );
    final label = OverflowText(
      text: title,
      maxLines: action ? 2 : 1,

      style: TextStyle(
        fontFamily: 'Inter',
        color: ink,
        fontWeight: FontWeight.w600,
        fontSize: action ? 16 : 14,
      ),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      enabled: !isDisabled,
      label: title,
      hint: description,
      excludeSemantics: true,
      onTap: isDisabled ? null : onTap,
      child: Opacity(
        opacity: isDisabled ? .42 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: action && !isSelected
                ? Colors.transparent
                : isSelected
                ? Color.alphaBlend(ink.withValues(alpha: .10), CortexGlass.fill)
                : CortexGlass.fill,

            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.accessory.withValues(alpha: .09),
                      blurRadius: 12,
                    ),
                  ]
                : null,
            border: action && !isSelected
                ? null
                : Border.all(
                    color: isSelected
                        ? ink.withValues(alpha: .45)
                        : CortexGlass.line,
                  ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: isDisabled
                  ? null
                  : () {
                      CortexHaptics.selectionClick();
                      onTap?.call();
                    },
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: generation
                      ? 82
                      : action
                      ? 50
                      : 46,
                ),
                child: generation
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 11,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                icon,
                                const SizedBox(height: 7),
                                FittedBox(fit: BoxFit.scaleDown, child: label),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: action ? 8 : 7,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            SizedBox(width: action ? 15 : 6),
                            if (action)
                              Expanded(child: label)
                            else
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: label,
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
  }
}
