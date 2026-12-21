import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../settings/preferences.dart';
import '../theme.dart';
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
    this.accessory, this.animate = true,
    this.smile = false,
  });
  final CortexLook look;
  final double size;
  final Color ink;
  final Color? accessory; final bool animate, smile;
  @override
  Widget build(BuildContext context) {
    final art = CustomPaint(
      key: ValueKey(look),
      size: Size.square(size),
      painter: _Face(look, ink, smile, accessory??AppColors.accessory),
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
  _Face(this.look, this.ink, this.smile, this.accent);
  final Color accent;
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
        if (f == 6) {
          lens
            ..moveTo(3, -5)
            ..lineTo(14, -12)
            ..lineTo(26, -5)
            ..lineTo(26, 6)
            ..lineTo(14, 12)
            ..lineTo(3, 6)
            ..close();
        } else if (f == 7) {
          lens
            ..moveTo(14.5, 12)
            ..cubicTo(-9, -3, 6, -18, 14.5, -8)
            ..cubicTo(23, -18, 38, -3, 14.5, 12)
            ..close();
        } else if (f == 8) {
          lens
            ..moveTo(3, -7)
            ..quadraticBezierTo(3, -12, 14, -12)
            ..quadraticBezierTo(27, -12, 27, -6)
            ..cubicTo(26, 14, 7, 21, 3, -1)
            ..close();
          c.drawLine(const Offset(0, -11), const Offset(10, -11), pen);
        } else if (f == 4) {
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
    // Solid silhouettes in the same 120-unit coordinate system as the shell.
    final glyph = Paint()..color = accent;
    void pill(double left, double top, double right, double bottom, double r) {
      c.drawRRect(
        RRect.fromLTRBR(left, top, right, bottom, Radius.circular(r)),
        glyph,
      );
    }

    switch (look.hat) {
      case 1:
        c.drawPath(
          Path()
            ..moveTo(32, 25)
            ..cubicTo(32, -10, 82, -10, 82, 21)
            ..lineTo(96, 21)
            ..quadraticBezierTo(104, 21, 104, 26)
            ..quadraticBezierTo(104, 30, 98, 30)
            ..lineTo(37, 30)
            ..quadraticBezierTo(32, 30, 32, 25)
            ..close(),
          glyph,
        );
      case 2:
        c.drawCircle(const Offset(60, -3), 6, glyph);
        c.drawPath(
          Path()
            ..moveTo(35, 19)
            ..cubicTo(36, -8, 84, -8, 85, 19)
            ..close(),
          glyph,
        );
        pill(30, 21, 90, 32, 5);
      case 3:
        // Rounded crown tips adapted from cortexite's Taç profile.
        c.drawPath(
          Path()
            ..moveTo(35, 23)
            ..lineTo(30, 3)
            ..quadraticBezierTo(29, -3, 35, 0)
            ..lineTo(46, 7)
            ..quadraticBezierTo(49, 9, 51, 5)
            ..lineTo(57, -5)
            ..quadraticBezierTo(60, -11, 63, -5)
            ..lineTo(69, 5)
            ..quadraticBezierTo(71, 9, 74, 7)
            ..lineTo(85, 0)
            ..quadraticBezierTo(91, -3, 90, 3)
            ..lineTo(85, 23)
            ..quadraticBezierTo(84, 28, 79, 28)
            ..lineTo(41, 28)
            ..quadraticBezierTo(36, 28, 35, 23)
            ..close(),
          glyph,
        );
      case 4:
        pill(38, -6, 82, 24, 5);
        pill(26, 21, 94, 29, 4);
      case 5:
        c.save();
        c.translate(85, 24);
        c.rotate(.55);
        for (final d in [-1.0, 1.0]) {
          c.drawPath(
            Path()
              ..moveTo(d * 3, -4)
              ..lineTo(d * 17, -13)
              ..quadraticBezierTo(d * 23, -16, d * 23, -8)
              ..lineTo(d * 23, 8)
              ..quadraticBezierTo(d * 23, 16, d * 17, 13)
              ..lineTo(d * 3, 4)
              ..close(),
            glyph,
          );
        }
        c.drawCircle(Offset.zero, 6, glyph);
        c.restore();
      case 6:
        // Cat ears
        for (final d in [-1.0, 1.0]) {
          c.save();
          c.translate(60, 0);
          c.scale(d, 1);
          c.drawPath(
            Path()
              ..moveTo(12, 15)
              ..lineTo(35, -1)
              ..quadraticBezierTo(40, -4, 40, 3)
              ..lineTo(40, 39)
              ..close(),
            glyph,
          );
          c.restore();
        }
      case 7:
        // Mortarboard
        pill(37, 14, 83, 30, 5);
        c.drawPath(
          Path()
            ..moveTo(17, 9)
            ..lineTo(60, -7)
            ..lineTo(103, 9)
            ..lineTo(60, 24)
            ..close(),
          glyph,
        );
        pill(96, 9, 100, 32, 2);
        pill(94, 27, 102, 39, 3);
      case 8:
        // Headphones
        c.drawPath(
          Path()
            ..moveTo(10, 58)
            ..cubicTo(10, -10, 110, -10, 110, 58)
            ..lineTo(104, 58)
            ..cubicTo(104, -1, 16, -1, 16, 58)
            ..close(),
          glyph,
        );
        pill(5, 44, 22, 75, 7);
        pill(98, 44, 115, 75, 7);
    }
  }

  @override
  bool shouldRepaint(_Face old) =>
      accent != old.accent ||
      look != old.look ||
      ink != old.ink ||
      smile != old.smile;
}
