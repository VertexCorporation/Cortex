// lib/settings/data_sync/storage_bar.dart
//
// Category-segmented storage bar with a legend, used for both device and
// cloud usage in Settings > Data & Sync.

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../theme.dart';

class StorageSegment {
  const StorageSegment({
    required this.label,
    required this.bytes,
    required this.color,
  });

  final String label;
  final int bytes;
  final Color color;
}

/// Human readable size: 0 B, 12 KB, 3.4 MB, 1.25 GB.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit == 0 ? 0 : (value < 10 ? 2 : (value < 100 ? 1 : 0));
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

/// A fixed, colour-blind-friendly palette that reads in light and dark mode.
class StoragePalette {
  const StoragePalette._();
  static const chats = Color(0xFF5B8DEF);
  static const images = Color(0xFFF2A541);
  static const documents = Color(0xFF43B88C);
  static const audio = Color(0xFFB57EDC);
  static const otherMedia = Color(0xFFE56B6F);
  static const models = Color(0xFF3FB6C6);
  static const cache = Color(0xFF9AA0A6);
}

class StorageBar extends StatelessWidget {
  const StorageBar({
    super.key,
    required this.segments,
    required this.totalLabel,
    this.loading = false,
  });

  final List<StorageSegment> segments;
  final String totalLabel;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final visible = segments.where((s) => s.bytes > 0).toList();
    final total = visible.fold<int>(0, (a, s) => a + s.bytes);
    final track = AppColors.border.withValues(alpha: 0.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          totalLabel,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: width * 0.04,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: loading || total == 0
                ? ColoredBox(color: track, child: const SizedBox.expand())
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, _) => Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < visible.length; i++) ...[
                          Expanded(
                            flex: _flex(visible[i].bytes, total, t),
                            child: ColoredBox(color: visible[i].color),
                          ),
                          if (i < visible.length - 1)
                            ColoredBox(
                              color: AppColors.background,
                              child: const SizedBox(width: 2),
                            ),
                        ],
                        Expanded(
                          flex: ((1 - t) * 10000).round().clamp(0, 10000),
                          child: ColoredBox(color: track),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (final s in segments)
              _LegendItem(segment: s, fontSize: width * 0.032),
          ],
        ),
      ],
    );
  }

  // Tiny categories still get a visible sliver.
  static int _flex(int bytes, int total, double t) {
    final share = bytes / total;
    return (share * t * 10000).round().clamp(t > 0 ? 40 : 0, 10000);
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.segment, required this.fontSize});

  final StorageSegment segment;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: segment.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '${segment.label}  ',
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: fontSize,
            ),
          ),
        ),
        Text(
          formatBytes(segment.bytes),
          style: TextStyle(color: AppColors.quinaryColor, fontSize: fontSize),
        ),
      ],
    );
  }
}
