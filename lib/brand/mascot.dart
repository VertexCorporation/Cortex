import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'geometry.dart';

enum CortexPose {
  idle, blink, smile, left, right, curious, thinking, happy, asleep, surprised, welcome,
}

/// The face is cut out of the shell, including over translucent backgrounds.
Path cortexFace({
  double gaze = 0,
  double lift = 0,
  double openness = 1,
  double smile = 0,
  double turn = 0,
  bool surprised = false,
}) {
  final face = Path()
    ..fillType = PathFillType.evenOdd
    ..addPath(CortexGeometry.shell, Offset.zero);
  for (final side in [-1, 1]) {
    final rect = Rect.fromCenter(
      center: Offset(60 + gaze + side * (14.4 - 3.24 * turn), 57 - lift),
      width: 8.4 - 1.89 * turn,
      height: (20.4 - 3.4 * turn) * openness,
    );
    face.addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)));
  }
  if (surprised) {
    face.addOval(const Rect.fromLTWH(56, 71, 8, 10));
  } else if (smile > 0) {
    final x = 60 + gaze * .875;
    final w = 8 * smile;
    face
      ..moveTo(x - w, 72 - 2 * smile)
      ..relativeQuadraticBezierTo(w, 8 * smile, 2 * w, 0)
      ..relativeQuadraticBezierTo(4 * smile, 2 * smile, 0, 4 * smile)
      ..relativeQuadraticBezierTo(-w, 9 * smile, -2 * w, 0)
      ..relativeQuadraticBezierTo(-4 * smile, -2 * smile, 0, -4 * smile)
      ..close();
  }
  return face;
}

class CortexMascot extends StatefulWidget {
  const CortexMascot({
    super.key,
    required this.size,
    required this.color,
    this.pose = CortexPose.idle,
  });

  final double size;
  final Color color;
  final CortexPose pose;

  @override
  State<CortexMascot> createState() => _CortexMascotState();
}

class _CortexMascotState extends State<CortexMascot>
    with SingleTickerProviderStateMixin {
  late final _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CortexMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) _sync();
  }

  void _sync() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _phase.reset();
    } else if (widget.pose == CortexPose.thinking) {
      if (!_phase.isAnimating) _phase.repeat();
    } else if (widget.pose == CortexPose.blink) {
      _phase.forward(from: 0);
    } else if (_phase.value != 0 || _phase.isAnimating) {
      _phase.animateBack(0, duration: const Duration(milliseconds: 140));
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.size),
    painter: _FacePainter(widget.pose, widget.color, _phase),
  );
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.pose, this.color, this.phase) : super(repaint: phase);

  final CortexPose pose;
  final Color color;
  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final wave = math.sin(phase.value * math.pi * 2);
    final pulse = math.sin(phase.value * math.pi);
    final greeting = pose == CortexPose.welcome;
    final thinking = pose == CortexPose.thinking || pose == CortexPose.idle;
    final blink = (1 - (phase.value - .5).abs() * 14).clamp(0.0, 1.0).toDouble();
    final gaze = switch (pose) {
      CortexPose.left => -8.0,
      CortexPose.right || CortexPose.welcome => 8.0,
      _ => thinking ? 8 * wave : 0.0,
    };
    canvas
      ..save()
      ..scale(size.shortestSide / 120)
      ..translate(60, 60)
      ..rotate(greeting ? math.pi / 20 : pose == CortexPose.curious ? -.16 : 0)
      ..translate(-60, -60)
      ..drawPath(
        cortexFace(
          gaze: gaze,
          lift: thinking ? 6 * pulse : greeting ? 2 : 0,
          turn: greeting ? 1 : 0,
          openness: switch (pose) {
            CortexPose.asleep => .15,
            CortexPose.blink => 1 - .88 * blink,
            CortexPose.happy => .55,
            _ => 1.0,
          },
          smile: switch (pose) {
            CortexPose.happy => 1.25,
            CortexPose.smile || CortexPose.welcome => 1.0,
            _ => 0.0,
          },
          surprised: pose == CortexPose.surprised,
        ),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.pose != pose || old.color != color || old.phase != phase;
}
