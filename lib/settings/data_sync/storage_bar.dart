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
    final total = segments.fold<int>(0, (a, s) => a + s.bytes);
    final track = AppColors.border.withValues(alpha: .5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Text(
            totalLabel,
            key: ValueKey(totalLabel),
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontSize: width * 0.04,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: LayoutBuilder(
              builder: (_, bounds) => ColoredBox(
                color: track,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final segment in segments)
                      _Share(
                        key: ValueKey(segment.label),
                        color: segment.color,
                        share: loading || total == 0
                            ? 0
                            : bounds.maxWidth * segment.bytes / total,
                      ),
                  ],
                ),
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
}

class _Share extends StatelessWidget {
  const _Share({super.key, required this.color, required this.share});
  final Color color;
  final double share;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: share),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450),
    curve: Curves.easeOutCubic,
    builder: (_, t, _) => SizedBox(
      width: t,
      child: ColoredBox(color: color),
    ),
  );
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
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: segment.bytes),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (_, bytes, _) => Text(
            formatBytes(bytes),
            style: TextStyle(color: AppColors.quinaryColor, fontSize: fontSize),
          ),
        ),
      ],
    );
  }
}
