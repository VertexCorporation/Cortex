import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../settings/preferences.dart';
import 'geometry.dart';
import 'mascot.dart';

typedef CortexLook = ({int eyes, int frames, int hat, int color});
CortexLook currentLook() => (
  eyes: Pref.cortexEyes.value,
  frames: Pref.cortexFrames.value,
  hat: Pref.cortexHat.value,
  color: Pref.cortexColor.value,
);

class HomeCortex extends StatelessWidget {
  const HomeCortex({super.key, required this.size, required this.ink});
  final double size;
  final Color ink;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Preferences.instance,
    builder: (_, _) => LookPreview(look: currentLook(), size: size, ink: ink),
  );
}

class LookPreview extends StatelessWidget {
  const LookPreview({
    super.key,
    required this.look,
    required this.size,
    required this.ink,
    this.animate = true,
    this.smile = false,
  });
  final CortexLook look;
  final double size;
  final Color ink;
  final bool animate, smile;
  @override
  Widget build(BuildContext context) {
    final art = CustomPaint(
      key: ValueKey(look),
      size: Size.square(size),
      painter: _Face(look, ink, smile),
    );
    if (!animate ||
        MediaQuery.disableAnimationsOf(context) ||
        Pref.motion.enabled) {
      return art;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      child: art,
    );
  }
}

class _Face extends CustomPainter {
  _Face(this.look, this.ink, this.smile);
  final CortexLook look;
  final Color ink;
  final bool smile;
  static const palette = [
    0,
    0xff9399ad,
    0xffff8278,
    0xffffad66,
    0xffffd561,
    0xffa7d96c,
    0xff42c9ad,
    0xff49c8ee,
    0xff628fff,
    0xffa58afa,
    0xffed8acb,
    0xffbc927c,
  ];
  @override
  void paint(Canvas c, Size size) {
    final body = look.color == 0 ? ink : Color(palette[look.color]);
    final dark = body.computeLuminance() > .22;
    final detail = dark ? const Color(0xff171721) : const Color(0xfffafaff);
    final fill = Paint()..color = body;
    final pen = Paint()
      ..color = detail
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.scale(size.width / 120);
    if (look.hat != 0) {
      c.translate(6, 11);
      c.scale(.9);
    }
    if (look.eyes == 0 && look.frames == 0 && !smile) {
      c.drawPath(cortexFace(), fill);
    } else {
      c.drawPath(CortexGeometry.shell, fill);
      final eye = Paint()..color = detail;
      for (final side in [-1, 1]) {
        final x = 60.0 + side * 14.4;
        c.save();
        c.translate(x, 57);
        if (look.frames != 0) c.scale(.76);
        switch (look.eyes) {
          case 1:
            c.drawCircle(Offset.zero, 4, eye);
          case 2:
            c.drawArc(
              const Rect.fromLTWH(-7, -4, 14, 14),
              math.pi,
              math.pi,
              false,
              pen..strokeWidth = 4,
            );
          case 3:
            c.drawOval(const Rect.fromLTWH(-7, -10, 14, 20), eye);
            c.drawCircle(const Offset(-2, -4), 3, fill);
          case 4:
            c.drawPath(
              Path()
                ..moveTo(0, -10)
                ..lineTo(3, -3)
                ..lineTo(9, 0)
                ..lineTo(3, 3)
                ..lineTo(0, 10)
                ..lineTo(-3, 3)
                ..lineTo(-9, 0)
                ..lineTo(-3, -3)
                ..close(),
              eye,
            );
          case 5:
            c.drawLine(
              const Offset(-6, 0),
              const Offset(6, 0),
              pen..strokeWidth = 4,
            );
          case 6:
            c.drawPath(
              Path()
                ..moveTo(0, 8)
                ..cubicTo(-18, -5, -6, -13, 0, -6)
                ..cubicTo(6, -13, 18, -5, 0, 8),
              eye,
            );
          case 7:
            c.drawPath(
              Path()
                ..moveTo(6.0 * side, -6)
                ..lineTo(-3.0 * side, 0)
                ..lineTo(6.0 * side, 6),
              pen..strokeWidth = 4,
            );
          case 8 when side == 1:
            c.drawLine(
              const Offset(-6, 0),
              const Offset(6, 0),
              pen..strokeWidth = 4,
            );
          default:
            c.drawRRect(
              RRect.fromLTRBR(-4.2, -10.2, 4.2, 10.2, const Radius.circular(5)),
              eye,
            );
        }
        c.restore();
      }
      if (smile) {
        c.drawArc(
          const Rect.fromLTWH(52, 66, 16, 12),
          0,
          math.pi,
          false,
          pen..strokeWidth = 3.5,
        );
      }
    }
    pen.strokeWidth = 2.4;
    if (look.frames != 0) {
      c.drawLine(const Offset(57, 56), const Offset(63, 56), pen);
      for (final side in [-1, 1]) {
        c.save();
        c.translate(60, 57);
        c.scale(side.toDouble(), 1);
        final f = look.frames;
        final lens = Path();
        if (f == 4) {
          lens.moveTo(3, -8);
          lens.lineTo(30, -12);
          lens.quadraticBezierTo(26, 13, 14, 11);
          lens.quadraticBezierTo(3, 11, 3, -8);
          lens.close();
        } else {
          lens.addRRect(
            RRect.fromLTRBR(
              3,
              f == 3 ? -8 : -11,
              26,
              f == 3 ? 8 : 12,
              Radius.circular(
                f == 1
                    ? 13
                    : f == 2
                    ? 3
                    : 7,
              ),
            ),
          );
        }
        c.drawPath(lens, pen);
        if (f == 5) {
          c.drawPath(
            lens,
            Paint()..color = detail.withValues(alpha: smile ? 1 : .66),
          );
          c.drawLine(
            const Offset(16, -4),
            const Offset(21, -4),
            Paint()
              ..color = body
              ..strokeWidth = 2,
          );
        }
        c.restore();
      }
    }
    if (look.hat == 0) return;
    final fabric = Paint()
      ..color = const [
        Colors.transparent,
        Color(0xff597ffc),
        Color(0xffff9962),
        Color(0xffffd355),
        Color(0xff383648),
        Color(0xffdc6c9b),
      ][look.hat];
    void draw(Path p) {
      c.drawPath(p, fabric);
      c.drawPath(p, pen..strokeWidth = 1.8);
    }

    switch (look.hat) {
      case 1:
        draw(
          Path()
            ..moveTo(34, 26)
            ..cubicTo(36, -16, 84, -12, 85, 26)
            ..close(),
        );
        draw(
          Path()..addRRect(
            RRect.fromLTRBR(52, 23, 99, 30, const Radius.circular(4)),
          ),
        );
      case 2:
        draw(
          Path()
            ..moveTo(33, 28)
            ..quadraticBezierTo(60, -30, 87, 28)
            ..close(),
        );
        draw(
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(60, -3), radius: 6)),
        );
        draw(
          Path()..addRRect(
            RRect.fromLTRBR(30, 19, 90, 32, const Radius.circular(5)),
          ),
        );
      case 3:
        draw(
          Path()
            ..moveTo(38, 26)
            ..lineTo(32, -2)
            ..lineTo(49, 11)
            ..lineTo(60, -8)
            ..lineTo(71, 11)
            ..lineTo(88, -2)
            ..lineTo(82, 26)
            ..close(),
        );
        c.drawCircle(
          const Offset(60, 17),
          4,
          Paint()..color = Colors.redAccent,
        );
      case 4:
        draw(
          Path()
            ..moveTo(40, 25)
            ..lineTo(37, -7)
            ..lineTo(83, -7)
            ..lineTo(80, 25)
            ..close(),
        );
        c.drawRect(
          const Rect.fromLTWH(40, 13, 40, 9),
          Paint()..color = Colors.deepPurpleAccent,
        );
        draw(
          Path()..addRRect(
            RRect.fromLTRBR(27, 21, 93, 28, const Radius.circular(4)),
          ),
        );
      case 5:
        c.translate(87, 24);
        c.rotate(.48);
        for (final d in [-1, 1]) {
          draw(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(d * 26.0, -25, d * 20.0, 1)
              ..quadraticBezierTo(d * 22.0, 24, 0, 0)
              ..close(),
          );
        }
        draw(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 6)));
    }
  }

  @override
  bool shouldRepaint(_Face old) =>
      look != old.look || ink != old.ink || smile != old.smile;
}
