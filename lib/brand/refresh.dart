import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../glass.dart';
import 'mascot.dart';

/// Let Flutter handle arming, cancellation, overscroll physics and semantics.
class CortexRefresh extends StatefulWidget {
  const CortexRefresh({super.key, required this.onRefresh, required this.child});

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<CortexRefresh> createState() => _CortexRefreshState();
}

class _CortexRefreshState extends State<CortexRefresh>
    with TickerProviderStateMixin {
  late final _pull = AnimationController(vsync: this);
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 940),
  );
  RefreshIndicatorStatus? _status;
  double _distance = 0;
  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _changed(RefreshIndicatorStatus? status) {
    _status = status;
    if (status == RefreshIndicatorStatus.drag) {
      _distance = 0;
      _spin.reset();
      _blink.reset();
      _pull.reset();
    } else if (status == RefreshIndicatorStatus.snap) {
      _pull.animateTo(1, duration: const Duration(milliseconds: 140));
    } else if (status == RefreshIndicatorStatus.done ||
        status == RefreshIndicatorStatus.canceled) {
      _pull.animateBack(0,
        duration: Duration(milliseconds: _reduced ? 0 : 260),
        curve: Curves.easeInCubic,
      ).whenCompleteOrCancel(() {
        if (mounted && _pull.isDismissed) _spin.stop();
      });
    }
  }

  bool _drag(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axis != Axis.vertical ||
        (_status != RefreshIndicatorStatus.drag &&
            _status != RefreshIndicatorStatus.armed)) return false;
    if (event is OverscrollNotification) {
      _distance -= event.overscroll;
    } else if (event is ScrollUpdateNotification) {
      _distance -= event.scrollDelta ?? 0;
    }
    final travel = (event.metrics.viewportDimension * .25).clamp(1.0, 180.0);
    _pull.value = (_distance / travel).clamp(0.0, 1.0).toDouble();
    return false;
  }

  Future<void> _refresh() async {
    if (_reduced) return widget.onRefresh();
    await Future.wait<void>([
      Future.sync(widget.onRefresh),
      _blink.forward(from: 0).orCancel.then<void>((_) async {
        if (!mounted) return;
        _spin.repeat();
        await Future<void>.delayed(const Duration(milliseconds: 160));
      }).onError<TickerCanceled>((_, _) {}),
    ]);
  }

  @override
  void dispose() {
    _spin.dispose();
    _blink.dispose();
    _pull.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold extends the body behind the app bar and reports its full inset.
    final inset = MediaQuery.paddingOf(context).top;
    final reduced = _reduced;
    return Stack(fit: StackFit.expand, children: [
      NotificationListener<ScrollNotification>(
        onNotification: _drag,
        child: RefreshIndicator.noSpinner(
          onStatusChange: _changed,
          onRefresh: _refresh,
          child: widget.child,
        ),
      ),
      Positioned(
        top: inset, left: 0, right: 0, height: 64,
        child: IgnorePointer(
          child: AnimatedBuilder(
              animation: Listenable.merge([_pull, _blink, _spin]),
              builder: (_, _) {
                final p = _pull.value;
                if (p == 0) return const SizedBox.shrink();
                final closing = _blink.isCompleted;
                final turns = closing ? 1 + _spin.value + (1 - p) * .5 : p;
                return Center(
                  child: Opacity(opacity: p.clamp(0.0, 1.0), child: Transform.translate(
                    offset: Offset(0, reduced ? 0 : (p - 1) * 30),
                    child: GlassClip(
                      radius: BorderRadius.circular(24),
                      child: Container(
                        width: 46, height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: CortexGlass.fill.withValues(alpha: .54),
                          border: Border.all(color: CortexGlass.line),
                        ),
                        alignment: Alignment.center,
                        child: Transform.rotate(
                          angle: reduced ? 0 : turns * 2 * math.pi,
                          child: CustomPaint(
                            size: const Size.square(26),
                            painter: _RefreshFace(CortexGlass.ink, _blink.value),
                          ),
                        ),
                      ),
                    ),
                  )),
                );
              },
            ),
        ),
      ),
    ]);
  }
}

class _RefreshFace extends CustomPainter {
  const _RefreshFace(this.color, this.phase);
  final Color color;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 120);
    final openness = 1 - .9 * math.sin(math.pi * phase);
    canvas.drawPath(cortexFace(openness: openness), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RefreshFace old) => old.phase != phase || old.color != color;
}

/// Same face as pull-to-refresh. A single turn follows the blink while the
/// parent refreshes. Reduced motion keeps the button still.
class CortexRefreshGlyph extends StatefulWidget {
  const CortexRefreshGlyph({super.key, required this.busy});
  final bool busy;

  @override
  State<CortexRefreshGlyph> createState() => _CortexRefreshGlyphState();
}

class _CortexRefreshGlyphState extends State<CortexRefreshGlyph>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );

  @override
  void didUpdateWidget(CortexRefreshGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.busy && !oldWidget.busy) _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final t = reduced ? 0.0 : _motion.value;
        final turn = const Interval(.29, 1, curve: Curves.easeInOutCubic).transform(t);
        return Opacity(
          opacity: 1 - .48 * math.sin(math.pi * turn),
          child: Transform.rotate(
            angle: turn * math.pi * 2,
            child: CustomPaint(
              size: const Size.square(26),
              painter: _RefreshFace(CortexGlass.ink, const Interval(0, .32).transform(t)),
            ),
          ),
        );
      },
    );
  }
}
