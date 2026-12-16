// lib/axon/helpers.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/app.dart';

// --- 1. ANIMATED AVATAR ---
/// A clean avatar that shows the user's first letter directly inside a circle
/// with NO inner frame. Premium users get a rainbow gradient effect on the
/// entire outer circle.
class AxonAvatar extends StatefulWidget {
  final String initials;
  final bool isSubscribed;
  final double size;
  final double fontSize;

  const AxonAvatar({
    super.key,
    required this.initials,
    required this.isSubscribed,
    required this.size,
    required this.fontSize,
  });

  @override
  State<AxonAvatar> createState() => _AxonAvatarState();
}

class _AxonAvatarState extends State<AxonAvatar>
    with SingleTickerProviderStateMixin {
  late AnimationController _borderController;

  @override
  void initState() {
    super.initState();
    _borderController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    if (widget.isSubscribed) {
      _borderController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AxonAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSubscribed && !oldWidget.isSubscribed) {
      _borderController.repeat();
    } else if (!widget.isSubscribed && oldWidget.isSubscribed) {
      _borderController.stop();
    }
  }

  @override
  void dispose() {
    _borderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double totalSize = widget.size;

    return SizedBox(
      width: totalSize,
      height: totalSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keep the entire subscription ring inside the circular clip.
          if (widget.isSubscribed)
            AnimatedBuilder(
              animation: _borderController,
              builder: (context, child) {
                return CustomPaint(
                  size: Size(totalSize, totalSize),
                  painter: _AvatarRingPainter(
                    animationValue: _borderController.value * 2 * math.pi,
                  ),
                );
              },
            ),

          // Core circle — just the letter, no inner container/frame
          Text(
            widget.initials,
            style: TextStyle(
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryColor.inverted,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarRingPainter extends CustomPainter {
  final double animationValue;

  _AvatarRingPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 2.0;
    final double radius = size.height / 2;
    final center = size.center(Offset.zero);

    // Rainbow gradient colors
    final List<Color> colors = [
      const Color(0xFFFF0080), // Pink
      const Color(0xFFFF4D4D), // Red
      const Color(0xFFFFAA00), // Orange
      const Color(0xFFFFDD00), // Yellow
      const Color(0xFF00CC76), // Green
      const Color(0xFF00AAFF), // Cyan
      const Color(0xFF7B61FF), // Purple
      const Color(0xFFFF0080), // Pink (loop)
    ];

    final Paint paint = Paint()
      ..shader = SweepGradient(
        colors: colors,
        startAngle: 0.0,
        endAngle: 2 * math.pi,
        transform: GradientRotation(animationValue),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius - strokeWidth / 2, paint);
  }

  @override
  bool shouldRepaint(covariant _AvatarRingPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
