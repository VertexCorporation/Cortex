import 'dart:ui';

/// Paths from cortexite/cortex-home.js, in the original SVG coordinates.
/// Shared by startup and chat. Treat the cached paths as immutable.
abstract final class CortexGeometry {
  static final shell = Path()
    ..moveTo(60, 9)
    ..quadraticBezierTo(72, 9, 84, 21)
    ..lineTo(99, 36)
    ..quadraticBezierTo(123, 60, 99, 84)
    ..lineTo(84, 99)
    ..quadraticBezierTo(60, 123, 36, 99)
    ..lineTo(21, 84)
    ..quadraticBezierTo(-3, 60, 21, 36)
    ..lineTo(36, 21)
    ..quadraticBezierTo(48, 9, 60, 9)
    ..close();
  static final hole = Path()
    ..moveTo(60, 34)
    ..quadraticBezierTo(66, 34, 72, 40)
    ..lineTo(80, 48)
    ..quadraticBezierTo(92, 60, 80, 72)
    ..lineTo(72, 80)
    ..quadraticBezierTo(60, 92, 48, 80)
    ..lineTo(40, 72)
    ..quadraticBezierTo(28, 60, 40, 48)
    ..lineTo(48, 40)
    ..quadraticBezierTo(54, 34, 60, 34)
    ..close();
  static final letters = <Path>[
    Path()
      ..moveTo(79, 27)
      ..quadraticBezierTo(79, 9, 60, 9)
      ..lineTo(31, 9)
      ..quadraticBezierTo(9, 9, 9, 31)
      ..lineTo(9, 69)
      ..quadraticBezierTo(9, 91, 31, 91)
      ..lineTo(60, 91)
      ..quadraticBezierTo(79, 91, 79, 73),
    Path()
      ..moveTo(182, 92)
      ..lineTo(182, 55)
      ..quadraticBezierTo(182, 36, 201, 36)
      ..lineTo(209, 36),
    Path()
      ..moveTo(240, 14)
      ..lineTo(240, 69)
      ..quadraticBezierTo(240, 92, 260, 92)
      ..moveTo(231, 36)
      ..lineTo(256, 36),
    Path()
      ..moveTo(327, 90)
      ..quadraticBezierTo(319, 92, 303, 92)
      ..quadraticBezierTo(278, 92, 278, 69)
      ..lineTo(278, 58)
      ..quadraticBezierTo(278, 36, 300, 36)
      ..lineTo(309, 36)
      ..quadraticBezierTo(329, 36, 329, 56)
      ..lineTo(329, 64)
      ..lineTo(280, 64),
    Path()
      ..moveTo(349, 36)
      ..lineTo(404, 92)
      ..moveTo(404, 36)
      ..lineTo(349, 92),
  ];
}
