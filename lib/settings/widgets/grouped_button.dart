import 'package:cortex/overflow.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:flutter/material.dart';

import '../../theme.dart';
import '../../app.dart';
import '../../design.dart';

/// The position of a row inside a thin, vertically stacked settings group.
enum SettingsRowPosition { standalone, first, middle, last }

/// A compact settings row with stable side borders and splash clipping.
class SettingsGroupedRow extends StatelessWidget {
  const SettingsGroupedRow({
    super.key,
    required this.position,
    required this.child,
    this.onTap,
    this.scale = 1,
    this.backgroundColor,
    this.verticalPadding,
    this.horizontalPadding,
    this.borderColor,
  });

  final SettingsRowPosition position;
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final Color? backgroundColor;
  final double? verticalPadding;
  final double? horizontalPadding;
  final Color? borderColor;

  BorderRadius get _radius {
    final radius = Radius.circular(22 * scale);
    switch (position) {
      case SettingsRowPosition.first:
        return BorderRadius.only(topLeft: radius, topRight: radius);
      case SettingsRowPosition.last:
        return BorderRadius.only(bottomLeft: radius, bottomRight: radius);
      case SettingsRowPosition.standalone:
        return BorderRadius.all(radius);
      case SettingsRowPosition.middle:
        return BorderRadius.zero;
    }
  }

  Border get _border {
    final side = BorderSide(
      color: borderColor ?? AppColors.border,
      width: scale.clamp(0.8, 1.25),
    );
    return Border(
      left: side,
      right: side,
      top:
          position == SettingsRowPosition.first ||
              position == SettingsRowPosition.standalone
          ? side
          : BorderSide.none,
      bottom:
          position == SettingsRowPosition.last ||
              position == SettingsRowPosition.standalone
          ? side
          : BorderSide.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = _radius;
    return ClipRRect(
      borderRadius: radius,
      child: Material(
        color: backgroundColor ?? CortexGlass.fill,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashFactory: InkRipple.splashFactory,
          splashColor: CortexGlass.ink.withValues(alpha: .24),
          highlightColor: CortexGlass.ink.withValues(alpha: .10),
          child: Container(
            // Paint the optional stroke without adding to the row's padding.
            foregroundDecoration: BoxDecoration(
              border: borderColor == null ? null : _border,
              // Keep the border geometry in sync with the clip and ink shape.
              // Without this, the outer ClipRRect cuts the stroke at corners.
              borderRadius: radius,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding ?? 16 * scale,
              vertical: verticalPadding ?? 11 * scale,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class SettingsGroupedColumn extends StatelessWidget {
  const SettingsGroupedColumn({
    super.key,
    required this.children,
    this.scale = 1,
    this.borderColor,
  });

  final List<Widget> children;
  final double scale;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final radius = BorderRadius.circular(22 * scale);
    return Material(
      clipBehavior: Clip.antiAlias,
      color: CortexGlass.fill,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor ?? CortexGlass.line),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// Shared standalone action used by language, profile, plan and destructive rows.
class SettingsActionRow extends StatelessWidget {
  const SettingsActionRow({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.backgroundColor,
    this.borderColor,
  });
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: SettingsGroupedRow(
        position: SettingsRowPosition.standalone,
        scale: (width / 375).clamp(0.85, 1.25),
        backgroundColor: backgroundColor,
        borderColor: borderColor,
        onTap: enabled ? onTap : null,
        child: Row(
          children: [
            Expanded(
              child: OverflowText(
                text: label,
                maxLines: 1,

                style: TextStyle(
                  color: AppColors.primaryColor.inverted,
                  fontSize: width * 0.041,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            VertexIcon(
              Icons.arrow_forward_ios,
              color: AppColors.primaryColor.inverted,
              size: CortexDesign.iconSize(width, tier: 1),
            ),
          ],
        ),
      ),
    );
  }
}
