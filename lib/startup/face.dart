import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../brand/geometry.dart';

enum Expression { idle, email, private, surprised, happy }

typedef _Features = ({double close, double gaze, double joy, double shock});

class _FeaturesTween extends Tween<_Features> {
  _FeaturesTween(_Features target) : super(end: target);
  @override
  _Features lerp(double t) => (
    close: lerpDouble(begin!.close, end!.close, t)!,
    gaze: lerpDouble(begin!.gaze, end!.gaze, t)!,
    joy: lerpDouble(begin!.joy, end!.joy, t)!,
    shock: lerpDouble(begin!.shock, end!.shock, t)!,
  );
}

/// Same local coordinates, path and resting pose as CortexSplashPainter.
class WelcomeFace extends StatelessWidget {
  const WelcomeFace({
    super.key,
    required this.pose,
    required this.caret,
    required this.reveal,
    required this.wink,
    required this.reduced,
  });
  final Expression pose;
  final double caret, reveal, wink;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final closed = pose == Expression.private;
    return TweenAnimationBuilder<_Features>(
      tween: _FeaturesTween((
        shock: pose == Expression.surprised ? 1.0 : 0.0,
        close: closed ? 1.0 : 0.0,
        joy: pose == Expression.happy ? 1.0 : 0.0,
        gaze: pose == Expression.email ? caret : .5,
      )),
      curve: Curves.easeOutCubic,
      duration: Duration(
        milliseconds: reduced
            ? 0
            : closed
            ? 105
            : 190,
      ),
      builder: (_, value, _) =>
          CustomPaint(painter: _Face(value, reveal, wink), size: Size.infinite),
    );
  }
}

class _Face extends CustomPainter {
  const _Face(this.state, this.look, this.wink);
  final _Features state;
  final double look, wink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 120);
    canvas.translate(-60, -60);
    canvas.drawPath(
      CortexGeometry.shell,
      Paint()..color = const Color(0xfff9f9f9),
    );
    final ink = Paint()..color = const Color(0xff0a0a0a);
    final line = Paint()
      ..color = ink.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    final shock = state.shock, joy = state.joy;
    canvas.translate(
      (state.gaze - .5) * 25 * look,
      look * (10 - joy * 9 - shock * 7),
    );
    for (final side in [-1, 1]) {
      final x = 60.0 + 14.4 * side;
      final shut = 1 - (1 - state.close) * (1 - (side == 1 ? wink : 0.0));
      final w = 8.4 + 7 * shut + 5 * shock + 5 * joy;
      final h = lerpDouble(20.4 + 3 * shock, 4.2, math.max(shut, joy))!;
      if (joy > .8) {
        canvas.drawPath(
          Path()
            ..moveTo(x - 7, 59)
            ..quadraticBezierTo(x, 59 - 13 * (joy - .8) * 5, x + 7, 59),
          line,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, 57 + shut * 2),
              width: w,
              height: h,
            ),
            Radius.circular(w / 2),
          ),
          ink,
        );
      }
    }
    final span = 9 + 4 * joy - 4 * shock;
    final y = 73.0 + shock * 5;
    canvas.drawPath(
      Path()
        ..moveTo(60 - span, y)
        ..quadraticBezierTo(60, 83 + joy * 5, 60 + span, y)
        ..quadraticBezierTo(60, 83 + joy * 5 - 20 * shock, 60 - span, y),
      line,
    );
  }

  @override
  bool shouldRepaint(_Face old) =>
      old.state != state || old.look != look || old.wink != wink;
}
