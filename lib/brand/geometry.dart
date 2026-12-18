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
}
