import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class MessageListSkeleton extends StatelessWidget {
  const MessageListSkeleton({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final count = (bounds.maxHeight / 108).floor().clamp(1, 5);
      return RepaintBoundary(
        child: Shimmer.fromColors(
          baseColor: AppColors.shimmerBase,
          highlightColor: AppColors.shimmerHighlight,
          child: Column(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: Align(
                    alignment: i.isEven ? const Alignment(.87, 0) : const Alignment(-.75, 0),
                    child: FractionallySizedBox(
                      widthFactor: const [.41, .72, .55, .68, .36][i],
                      heightFactor: i.isEven ? .42 : .69,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.tertiaryColor,
                          borderRadius: BorderRadius.circular(i.isEven ? 28 : 14),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
