import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand/geometry.dart';
import '../brand/mascot.dart';

class CortexStartupSplash extends StatefulWidget {
  const CortexStartupSplash({
    super.key,
    required this.onComplete,
    this.ready = false,
  });

  final VoidCallback onComplete;
  final bool ready;
  static const duration = Duration(milliseconds: 2160);
  static const background = Color(0xFF0A0A0A);

  @override
  State<CortexStartupSplash> createState() => _CortexStartupSplashState();
}

class _CortexStartupSplashState extends State<CortexStartupSplash>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: CortexStartupSplash.duration,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) _checkReady();
    });
  bool _completed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
    } else if (_progress.isDismissed) {
      _progress.forward();
    }
  }

  @override
  void didUpdateWidget(CortexStartupSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready) _checkReady();
  }

  // Hold the smile on slow boot. Never replay the intro or reveal an empty UI.
  void _checkReady() {
    if (_completed || !_progress.isCompleted || !widget.ready) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _completed || !widget.ready) return;
      _completed = true;
      widget.onComplete();
    });
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
    child: ColoredBox(
      color: CortexStartupSplash.background,
      child: Center(
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size.square(184),
            painter: CortexSplashPainter(_progress),
          ),
        ),
      ),
    ),
  );
}

class CortexSplashPainter extends CustomPainter {
  CortexSplashPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = progress.value * CortexStartupSplash.duration.inMilliseconds;
    double segment(double start, double duration) =>
        ((ms - start) / duration).clamp(0.0, 1.0).toDouble();
    double ease(double start, double duration) {
      final t = segment(start, duration);
      return t * t * (3 - 2 * t);
    }

    const ink = Color(0xFFF9F9F9);
    final remaining = 1 - segment(360, 640);
    final move = ease(1000, 380);
    final fill = ease(690, 260);
    final wake = ease(970, 210);
    final blink = ease(1360, 75) - ease(1435, 105);
    final turn = ease(1550, 390);
    final smile = ease(1650, 340);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / 416)
      ..translate(-206, -51);

    // A single linear contraction around the original 'o'. Only after every
    // stroke disappears does the core move to the center of the screen.
    if (remaining > 0) {
      canvas
        ..save()
        ..translate(131, 64)
        ..scale(remaining)
        ..translate(-131, -64);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = ink.withValues(alpha: remaining);
      for (final (i, path) in CortexGeometry.letters.indexed) {
        stroke.strokeWidth = i == 0 ? 17 : 15.5;
        canvas.drawPath(path, stroke);
      }
      canvas.restore();
    }

    canvas
      ..translate(131 + 75 * move, 64 - 13 * move)
      ..scale(.7 + 1.12 * move)
      ..rotate(turn * math.pi / 20)
      ..translate(-60, -60);
    final paint = Paint()..color = ink;
    if (wake == 0) {
      canvas.drawPath(CortexGeometry.shell, paint);
      if (fill < 1) {
        canvas
          ..translate(60, 60)
          ..scale(1 - fill)
          ..translate(-60, -60)
          ..drawPath(
            CortexGeometry.hole,
            paint..color = CortexStartupSplash.background,
          );
      }
    } else {
      canvas.drawPath(
        cortexFace(
          gaze: 8 * turn,
          lift: 2 * turn,
          turn: turn,
          openness: wake * (1 - .88 * blink),
          smile: smile,
        ),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CortexSplashPainter old) => old.progress != progress;
}
