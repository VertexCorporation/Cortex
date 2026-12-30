import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

const axonOpenDuration = Duration(milliseconds: 200);

/// A completed animateTo(0) still reports AnimationStatus.completed.
/// Only a fully visible, stationary drawer owns predictive back.
bool axonOwnsBack(AnimationController drawer) =>
    !drawer.isAnimating && drawer.value == drawer.upperBound;

Duration axonSettleDuration({
  required double from,
  required double target,
  required bool reduced,
}) {
  if (reduced) return Duration.zero;
  final millis = target > 0 ? axonOpenDuration.inMilliseconds : 210;
  return Duration(milliseconds: (millis * (target - from).abs()).round());
}

/// Keep the entire underlying page, including the composer and navigation,
/// on a single plane. The system status bar stays outside this transform.
class AxonBackdrop extends StatefulWidget {
  const AxonBackdrop({super.key, required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  State<AxonBackdrop> createState() => _AxonBackdropState();
}

class _AxonBackdropState extends State<AxonBackdrop> {
  final _snapshot = SnapshotController();

  @override
  void dispose() {
    _snapshot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final reduced = MediaQuery.disableAnimationsOf(context);
    // The far side softens gently at first, then catches up as Axon settles.
    final catchUp = const Interval(
      .56,
      1,
      curve: Curves.easeInOut,
    ).transform(p);
    final sigma = p * (11 + 17 * catchUp);
    // Only keep a raster while moving. At rest the original page stays live.
    _snapshot.allowSnapshotting = !reduced && p > 0 && p < 1;
    return ClipRect(
      child: ImageFiltered(
        enabled: sigma > 0,
        imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Transform.scale(
          scale: reduced ? 1 : 1 - .04 * p,
          child: SnapshotWidget(
            controller: _snapshot,
            mode: SnapshotMode.permissive,
            autoresize: true,
            painter: _AxonFog(p, sigma),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Blend extra diffusion across the same full-width frame. The gradient
/// travels with the drag, never with the translated edge of the menu.
class _AxonFog extends SnapshotPainter {
  _AxonFog(this.progress, this.baseSigma);
  final double progress;
  final double baseSigma;

  @override
  bool shouldRepaint(_AxonFog oldPainter) => progress != oldPainter.progress;

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    // Platform views that can't be captured retain the common blur and scale.
    painter(context, offset);
  }

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    final canvas = context.canvas;
    final src = Offset.zero & sourceSize;
    final dst = offset & size;
    canvas.drawImageRect(image, src, dst, Paint());
    // Gaussian variances add. Keep the near side proportional to the
    // gesture even while the common blur is catching up on the right.
    final near = 28 * progress;
    final sigma = math.sqrt(math.max(0.0, near * near - baseSigma * baseSigma));
    if (sigma < .1) return;
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
    );
    final center = .34 + .69 * progress;
    canvas.drawRect(
      dst,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          Offset(dst.left + (center - .48) * size.width, dst.center.dy),
          Offset(dst.left + (center + .48) * size.width, dst.center.dy),
          const [
            Colors.white,
            Color(0xEEFFFFFF),
            Color(0x80FFFFFF),
            Color(0x12FFFFFF),
            Colors.transparent,
          ],
          const [0, .2, .5, .8, 1],
        ),
    );
    canvas.restore();
  }
}

/// Only the footer trails the gesture. Keep it mounted until it has faded
/// out, without delaying interaction with the conversation underneath.
class AxonTransition extends StatelessWidget {
  const AxonTransition({
    super.key,
    required this.progress,
    required this.surface,
    required this.child,
  });

  final double progress;
  final Color surface;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      tween: Tween(end: const Interval(.39, .89).transform(progress)),
      child: child,
      builder: (context, footer, child) {
        final hidden = progress == 0 && footer == 0;
        return Offstage(
          offstage: hidden,
          child: TickerMode(
            enabled: !hidden,
            child: IgnorePointer(
              ignoring: progress == 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color.alphaBlend(
                        (surface.computeLuminance() < .5
                                ? Colors.white
                                : Colors.black)
                            .withValues(alpha: .10 * progress),
                        surface.withValues(alpha: .53 * progress),
                      ),
                      surface.withValues(alpha: .53 * progress),
                    ],
                    stops: const [0, .72],
                  ),
                ),
                child: _AxonMotion(
                  progress: progress,
                  footer: reduced ? progress : footer,
                  reduced: reduced,
                  child: child!,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AxonMotion extends InheritedWidget {
  const _AxonMotion({
    required this.progress,
    required this.footer,
    required this.reduced,
    required super.child,
  });

  final double progress;
  final double footer;
  final bool reduced;

  @override
  bool updateShouldNotify(_AxonMotion oldWidget) =>
      progress != oldWidget.progress ||
      footer != oldWidget.footer ||
      reduced != oldWidget.reduced;
}

/// Move the header, shortcuts and history together, independently of the glass.
class AxonBody extends StatelessWidget {
  const AxonBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = context.dependOnInheritedWidgetOfExactType<_AxonMotion>();
    final p = motion?.progress ?? 1.0;
    final remaining = motion == null || motion.reduced ? 0.0 : 1 - p;
    final sigma = 4 * remaining * remaining;
    return IgnorePointer(
      ignoring: p < .5,
      child: LayoutBuilder(builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final dx = -.30 * remaining * constraints.maxWidth;
        return Transform.translate(
          offset: Offset((dx * dpr).roundToDouble() / dpr, 0),
          // Keep the mask in the moving body's coordinates. Its trailing
          // edge reaches zero alpha before the translated layer ends.
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) {
              final width = .90 * remaining * (2 - remaining);
              final opacity = p * (.42 + .58 * p);
              final ink = Colors.white.withValues(alpha: opacity);
              if (width == 0) {
                return LinearGradient(colors: [ink, ink]).createShader(bounds);
              }
              return LinearGradient(
                colors: [
                  ink,
                  Colors.white.withValues(alpha: opacity * .90),
                  Colors.white.withValues(alpha: opacity * .50),
                  Colors.white.withValues(alpha: opacity * .10),
                  Colors.transparent,
                ],
                stops: [
                  1 - width,
                  1 - .8 * width,
                  1 - .5 * width,
                  1 - .2 * width,
                  1,
                ],
              ).createShader(bounds);
            },
            child: ImageFiltered(
              enabled: sigma > .1,
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: RepaintBoundary(child: child),
            ),
          ),
        );
      }),
    );
  }
}

class AxonFooterAction extends StatelessWidget {
  const AxonFooterAction({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = context.dependOnInheritedWidgetOfExactType<_AxonMotion>();
    final t = motion?.footer ?? 1.0;
    // Keep the hit target and visual center fixed throughout the reveal.
    final sigma = motion == null || motion.reduced ? 0.0 : 5.0 * (1 - t);
    return IgnorePointer(
      ignoring: t < .55 || (motion?.progress ?? 1) < .5,
      child: Opacity(
        opacity: t,
        child: ImageFiltered(
          enabled: sigma > 0 && t > 0,
          imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: child,
        ),
      ),
    );
  }
}
