import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/inbox/widgets/tiles/actions/buttons.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A styled button for use inside the [ActionPanel].
///
/// This is a stateless and highly configurable widget that displays an optional
/// leading icon and a text label. It is designed to be a menu item in a pop-up panel.
class ActionPanelButton extends StatelessWidget {
  /// The asset path for the SVG icon to be displayed. If null, no icon is shown.
  final String? iconAsset;

  /// A custom Widget (e.g. standard Icon) to display if iconAsset is not provided.
  final Widget? customIcon;

  /// The color to apply to the icon.
  final Color iconColor;

  /// The text label for the button.
  final String text;

  /// The color for the text label.
  final Color textColor;

  /// The callback function that is executed when the button is pressed.
  final VoidCallback onPressed;

  const ActionPanelButton({
    super.key,
    this.iconAsset,
    this.customIcon,
    required this.iconColor,
    required this.text,
    required this.textColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    // Tablet detection
    final bool isTablet = screenWidth > 600;

    // Define a consistent container size for the icon to ensure all buttons have the same alignment.
    // Use fixed sizes for tablet to prevent buttons from being too large
    final double iconContainerSize = isTablet ? 22.0 : screenWidth * 0.05;

    // Fixed padding and font sizes for tablet to ensure consistent, compact layout
    final double paddingV = isTablet ? 10.0 : screenWidth * 0.03;
    final double paddingH = isTablet ? 12.0 : screenWidth * 0.03;
    final double minHeight = isTablet ? 40.0 : screenWidth * 0.1;
    final double fontSize = isTablet ? 14.0 : screenWidth * 0.035;
    final double iconGap = isTablet ? 10.0 : screenWidth * 0.03;

    return TextButton(
      onPressed: () {
        CortexHaptics.lightImpact();
        onPressed();
      },
      style: TextButton.styleFrom(
        // Use the button's foregroundColor property for the ripple effect.
        foregroundColor: textColor.withValues(alpha: 0.1),
        padding: EdgeInsets.symmetric(
          vertical: paddingV,
          horizontal: paddingH,
        ),
        // Ensure the button has a minimum height for a good tap target size.
        minimumSize: Size(0, minHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        // Align content to the start (left).
        alignment: Alignment.centerLeft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
              8.0), // Subtle rounded corners for the ripple
        ),
      ),
      child: Row(
        mainAxisSize:
            MainAxisSize.min, // The row should only be as wide as its content.
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Only build the icon container if an icon asset or customIcon is provided.
          if (iconAsset != null)
            SizedBox(
              width: iconContainerSize,
              height: iconContainerSize,
              child: Center(
                child: SvgPicture.asset(
                  iconAsset!,
                  colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                  // The icon itself can be slightly smaller than its container for better visual spacing.
                  width: CortexDesign.icon,
                  height: CortexDesign.icon,
                ),
              ),
            )
          else if (customIcon != null)
            SizedBox(
              width: iconContainerSize,
              height: iconContainerSize,
              child: Center(
                child: customIcon,
              ),
            ),
          SizedBox(width: iconGap),
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: Text(
                      text,
                      maxLines: 2,
                      style: TextStyle(
                        color: textColor,
                        fontSize: fontSize,
                        fontWeight:
                            FontWeight.w500, // Medium weight for clarity
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
