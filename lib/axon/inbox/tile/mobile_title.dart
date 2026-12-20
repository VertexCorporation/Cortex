import 'package:cortex/brand/icon.dart';
import 'package:flutter/material.dart';

class AxonMobileTitle extends StatelessWidget {
  const AxonMobileTitle({
    super.key,
    required this.title,
    required this.starred,
    required this.active,
    required this.color,
  });

  final String title;
  final bool starred;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (starred) ...[
          VertexIcon(Icons.star_rounded, size: 18, color: color.withValues(alpha: 0.8)),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
