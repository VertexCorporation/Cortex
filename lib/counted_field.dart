import 'package:flutter/material.dart';

/// Reserve half a line above the field. Clip only the stroke under the
/// counter, so the surface behind it can be translucent or textured.
class CountedField extends StatelessWidget {
  const CountedField({
    super.key,
    required this.controller,
    required this.limit,
    this.reserveCounterSpace = false,
    required this.child,
  });
  final TextEditingController controller;
  final int? limit;
  final bool reserveCounterSpace;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final counted = limit != null && limit! > 0;
    if (!counted && !reserveCounterSpace) return child;
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      inherit: false,
      fontFamily: Theme.of(context).textTheme.bodySmall?.fontFamily ?? 'Inter',
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w500,
      color: colors.onSurfaceVariant,
    );
    if (!counted) {
      // Match the other fields without imposing an email limit or drawing a counter.
      final measure = TextPainter(
        text: TextSpan(text: '0/00', style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final inset = measure.height / 2;
      measure.dispose();
      return Padding(padding: EdgeInsets.only(top: inset), child: child);
    }
    return ValueListenableBuilder(
      valueListenable: controller,
      child: child,
      builder: (context, value, field) {
        final count = '${value.text.characters.length}/$limit';
        final measure = TextPainter(
          text: TextSpan(text: count, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final height = measure.height;
        final width = measure.width.ceilToDouble();
        measure.dispose();
        return Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(top: height / 2),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: width),
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 160,
                ),
                curve: Curves.easeOutCubic,
                child: field,
                builder: (_, w, child) =>
                    ClipPath(clipper: _CounterGap(w), child: child),
              ),
            ),
            Positioned(
              top: 0,
              right: 18,
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: Duration(
                    milliseconds: MediaQuery.disableAnimationsOf(context)
                        ? 0
                        : 100,
                  ),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerRight,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    count,
                    key: ValueKey(count),
                    style: style,
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CounterGap extends CustomClipper<Path> {
  const _CounterGap(this.width);
  final double width;
  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect((Offset.zero & size).inflate(5)),
    Path()..addRect(Rect.fromLTWH(size.width - 22 - width, -3, width + 8, 5)),
  );
  @override
  bool shouldReclip(_CounterGap old) => width != old.width;
}
