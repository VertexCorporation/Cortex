import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand/geometry.dart';

class CortexStartupSplash extends StatefulWidget {
  const CortexStartupSplash({
    super.key,
    required this.onComplete,
    this.ready = false,
  });

  final VoidCallback onComplete;
  final bool ready;
  static const turnDuration = Duration(milliseconds: 500);
  static const smileHold = Duration(milliseconds: 320);
  static const background = Color(0xFF0A0A0A);

  @override
  State<CortexStartupSplash> createState() => _CortexStartupSplashState();
}

class _CortexStartupSplashState extends State<CortexStartupSplash>
    with SingleTickerProviderStateMixin {
  final _deck = StartupDeck();
  late final _progress = AnimationController(
    vsync: this,
    duration: CortexStartupSplash.turnDuration,
  )..addStatusListener(_onStatus);

  StartupLook _from = StartupLook.plain;
  late StartupLook _to = _deck.next(_from);
  int _turn = 0;
  Timer? _hold;
  bool _completed = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_completed) return;
    if (_reduced) {
      _hold?.cancel();
      _hold = null;
      _progress.stop();
      _from = _to = StartupLook.smile;
      _progress.reset();
      _finishReduced();
    } else if (!_progress.isAnimating && _hold == null) {
      if (_from == _to) {
        if (widget.ready) {
          _holdSmile();
          return;
        }
        _to = _deck.next(_from);
      }
      _progress.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(CortexStartupSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_completed) return;
    if (_reduced) {
      _finishReduced();
    } else if (!widget.ready && _hold != null) {
      _hold!.cancel();
      _hold = null;
      _advance();
    }
  }

  void _finishReduced() {
    if (!widget.ready) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _reduced) _complete();
    });
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _completed || _reduced) return;
    // Sample readiness only when upright. A randomly selected smile can
    // serve as the last frame too, without a second identical turn.
    if (widget.ready && _to == StartupLook.smile) {
      _holdSmile();
    } else {
      setState(_advance);
    }
  }

  void _advance() {
    _from = _to;
    _to = widget.ready ? StartupLook.smile : _deck.next(_from);
    _turn++;
    _progress.forward(from: 0);
  }

  void _holdSmile() {
    _hold = Timer(CortexStartupSplash.smileHold, _complete);
  }

  void _complete() {
    if (!mounted || _completed || !widget.ready) return;
    _completed = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _hold?.cancel();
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
            painter: CortexSplashPainter(
              _progress,
              from: _from,
              to: _to,
              clockwise: _turn.isEven,
            ),
          ),
        ),
      ),
    ),
  );
}

enum StartupLook { plain, glasses, shades, laughing, sparkle, wink, smile }

/// Shuffle all seven looks without a repeat at the seam. The initial native
/// plain face counts as the first draw of the first round.
class StartupDeck {
  StartupDeck([this.random]);

  final math.Random? random;
  final _remaining = StartupLook.values
      .where((look) => look != StartupLook.plain)
      .toList();
  bool _first = true;

  StartupLook next(StartupLook previous) {
    if (_first || _remaining.isEmpty) {
      if (!_first) _remaining.addAll(StartupLook.values);
      _first = false;
      _remaining.shuffle(random);
      if (_remaining.last == previous) {
        final other = _remaining.first;
        _remaining[0] = _remaining.last;
        _remaining.last = other;
      }
    }
    return _remaining.removeLast();
  }
}

class CortexSplashPainter extends CustomPainter {
  CortexSplashPainter(
    this.progress, {
    required this.from,
    required this.to,
    required this.clockwise,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final StartupLook from;
  final StartupLook to;
  final bool clockwise;
  static const _ink = Color(0xFFF9F9F9);
  static const _dark = CortexStartupSplash.background;

  static double _ease(double value) {
    final t = value.clamp(0.0, 1.0).toDouble();
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final rotation = _ease((t - .11) / .78);
    final fade = _ease((t - .31) / .38);
    final wave = math.sin(math.pi * t);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / 184);
    if (t > 0 && t < 1) {
      final u = 1 - t;
      final radius = 54 + 29 * (1 - u * u * u);
      final glow = Rect.fromCircle(center: Offset.zero, radius: radius + 9);
      canvas
        ..drawCircle(
          Offset.zero,
          radius + 9,
          Paint()..shader = RadialGradient(colors: [
            _ink.withValues(alpha: .095 * wave),
            _ink.withValues(alpha: 0),
          ]).createShader(glow),
        )
        ..drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.15
            ..color = _ink.withValues(alpha: .28 * wave),
        );
    }
    canvas
      ..scale(1 + .038 * wave)
      ..rotate((clockwise ? 1 : -1) * 2 * math.pi * rotation)
      ..translate(-60, -60)
      ..drawPath(CortexGeometry.shell, Paint()..color = _ink);
    _features(canvas, from, 1 - fade);
    _features(canvas, to, fade);
    canvas.restore();
  }

  static final _shades = Path()
    ..moveTo(30, 47)
    ..lineTo(90, 47)
    ..lineTo(87, 59)
    ..quadraticBezierTo(85, 68, 75, 68)
    ..quadraticBezierTo(64, 68, 63, 58)
    ..lineTo(62, 53)
    ..lineTo(58, 53)
    ..lineTo(57, 58)
    ..quadraticBezierTo(56, 68, 45, 68)
    ..quadraticBezierTo(35, 68, 33, 59)
    ..close();

  // Rounded four-point glint, centered on the local origin.
  static final _glint = Path()
    ..moveTo(0, -5)
    ..quadraticBezierTo(.65, -.65, 4.4, 0)
    ..quadraticBezierTo(.65, .65, 0, 5)
    ..quadraticBezierTo(-.65, .65, -4.4, 0)
    ..quadraticBezierTo(-.65, -.65, 0, -5)
    ..close();

  static final _grin = Path()
    ..moveTo(51, 73)
    ..quadraticBezierTo(60, 83, 69, 73);

  static final _wink = Path()
    ..moveTo(68, 58)
    ..quadraticBezierTo(75, 52, 82, 58);

  static final _happyEyes = Path()
    ..moveTo(38, 58)
    ..quadraticBezierTo(45, 45, 52, 58)
    ..moveTo(68, 58)
    ..quadraticBezierTo(75, 45, 82, 58);

  void _features(Canvas canvas, StartupLook look, double opacity) {
    if (opacity <= 0) return;
    // Fade each costume as a group, without fading the shared silhouette.
    if (opacity < 1) {
      canvas.saveLayer(
        const Rect.fromLTRB(20, -8, 116, 88),
        Paint()..color = _ink.withValues(alpha: opacity),
      );
    }
    final fill = Paint()..color = _dark;
    final line = Paint()
      ..color = _dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (look == StartupLook.shades) {
      canvas.drawPath(_shades, fill);
      line
        ..color = _ink
        ..strokeWidth = 2.4;
      for (final x in [41.0, 71.0]) {
        canvas.drawLine(Offset(x, 57), Offset(x + 4, 52), line);
      }
    } else if (look == StartupLook.sparkle) {
      final reflection = Paint()..color = _ink;
      for (final x in const [45.6, 74.4]) {
        canvas
          ..drawOval(Rect.fromCenter(
            center: Offset(x, 57), width: 19, height: 26,
          ), fill)
          ..save()
          ..translate(x - 2, 53.5)
          ..drawPath(_glint, reflection)
          ..restore()
          ..drawCircle(Offset(x + 3.5, 62), 1.9, reflection);
      }
    } else if (look == StartupLook.laughing) {
      canvas.drawPath(_happyEyes, line);
    } else {
      final specs = look == StartupLook.glasses;
      for (final x in [45.6, 74.4]) {
        if (look == StartupLook.wink && x > 60) {
          canvas.drawPath(_wink, line..strokeWidth = 5);
          continue;
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, 57),
              width: specs ? 6 : 8.4,
              height: specs ? 12 : 20.4,
            ),
            const Radius.circular(5),
          ),
          fill,
        );
        if (specs) {
          canvas.drawCircle(Offset(x, 57), 11.8, line..strokeWidth = 3);
        }
      }
      if (specs) {
        canvas
          ..drawLine(const Offset(57, 56), const Offset(63, 56), line)
          ..drawLine(const Offset(28, 53), const Offset(34, 55), line)
          ..drawLine(const Offset(86, 55), const Offset(92, 53), line);
      }
    }
    if (look == StartupLook.laughing || look == StartupLook.smile) {
      canvas.drawPath(_grin, line);
    }
    if (opacity < 1) canvas.restore();
  }

  @override
  bool shouldRepaint(CortexSplashPainter old) =>
      old.progress != progress ||
      old.from != from ||
      old.to != to ||
      old.clockwise != clockwise;
}
