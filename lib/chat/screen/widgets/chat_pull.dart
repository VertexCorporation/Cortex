import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../brand/mascot.dart';

/// Leave rightward drags to Axon and let nested carousels win first.
class _LeftDrag extends HorizontalDragGestureRecognizer {
  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && event.delta.dx > 0 &&
        event.position.dx - _origin > 5 && !_started) {
      resolve(GestureDisposition.rejected);
      return;
    }
    super.handleEvent(event);
  }

  double _origin = 0;
  bool _started = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _origin = event.position.dx;
    _started = false;
    super.addAllowedPointer(event);
  }
}

/// While the ring is visible, unwind the pull before scrolling history.
/// Only attach to the conversation list, never nested message scrollables.
class ChatPullPhysics extends ScrollPhysics {
  const ChatPullPhysics(this._rewind, {super.parent});
  final double Function(double) _rewind;

  @override
  ChatPullPhysics applyTo(ScrollPhysics? ancestor) =>
      ChatPullPhysics(_rewind, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final remaining = offset > 0 ? _rewind(offset) : offset;
    return super.applyPhysicsToUserOffset(position, remaining);
  }
}

class ChatPull extends StatefulWidget {
  const ChatPull({
    super.key,
    required this.child,
    required this.bottom,
    required this.label,
    required this.onNew,
    required this.onSync,
  });

  static ScrollPhysics physicsOf(BuildContext context) {
    const base = AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics());
    final state = context.findAncestorStateOfType<_ChatPullState>();
    return state == null ? base : ChatPullPhysics(state._rewind, parent: base);
  }

  final Widget child;
  final double bottom;
  final String label;
  final VoidCallback? onNew;
  final Future<bool> Function()? onSync;

  @override
  State<ChatPull> createState() => _ChatPullState();
}

class _ChatPullState extends State<ChatPull> with TickerProviderStateMixin {
  static const _threshold = 116.0;
  static const _extra = 54.0;
  late final _pull = AnimationController(
    vsync: this, upperBound: 1 + _extra / _threshold,
  );
  bool _ready = false;

  double _rewind(double offset) {
    if (_pointer == null || _side || _distance <= 0) return offset;
    final used = math.min(offset, _distance);
    _move(-used, false);
    return offset - used;
  }
  late final _pulse = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 940),
  );
  final _edge = OverlayPortalController();
  int? _pointer;
  double _distance = 0;
  bool _side = false;
  bool _busy = false;
  bool? _result;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    _pull.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _move(double delta, bool side) {
    if (_busy || _pointer == null || (_distance > 0 && side != _side)) return;
    final threshold = side ? 108.0 : _threshold;
    final armed = _ready;
    if (side && !_edge.isShowing) _edge.show();
    _side = side;
    _distance = (_distance + delta).clamp(0.0, threshold + (side ? 18 : _extra));
    // Small finger corrections after the haptic should not disarm the pull.
    _ready = _distance >= threshold - (!side && armed ? 12.0 : 0.0);
    _pull.value = side ? math.min(1.0, _distance / threshold) : _distance / threshold;
    if (!armed && _ready) HapticFeedback.lightImpact();
  }

  bool _scroll(ScrollNotification n) {
    if (widget.onNew == null || n.depth != 0 || n.metrics.axis != Axis.vertical ||
        _side || _pointer == null) {
      return false;
    }
    if (n is OverscrollNotification && n.dragDetails != null &&
        (n.overscroll > 0 || _distance > 0)) {
      _move(n.overscroll, false);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null) {
      if (n.metrics.extentAfter > 0) {
        if (_distance > 0) _move(n.scrollDelta ?? 0.0, false);
      } else if (n.metrics.outOfRange) {
        _move(-n.dragDetails!.delta.dy, false);
      }
    }
    return false;
  }

  void _down(PointerDownEvent e) {
    if (_busy) return;
    if (_pointer != null) {
      _finish(false);
      return;
    }
    if (_edge.isShowing) _edge.hide();
    _pull.reset();
    _distance = 0;
    _ready = false;
    _side = false;
    _result = null;
    _pulse.reset();
    _pointer = e.pointer;
  }

  Future<void> _finish(bool released) async {
    if (_pointer == null) return;
    _pointer = null;
    final commit = released && _ready &&
        ModalRoute.isCurrentOf(context) != false;
    if (commit && _side && widget.onSync != null) {
      _busy = true;
      _pulse.reset();
      if (!_still) _pulse.repeat();
      try {
        _result = await widget.onSync!();
      } catch (_) {
        _result = false;
      }
      if (!mounted) return;
      _pulse.stop();
      if (_result == false) {
        _pulse.reset();
        setState(() {});
        await Future<void>.delayed(const Duration(milliseconds: 480));
        if (!mounted) return;
      }
      _busy = false;
    } else if (commit && !_side && widget.onNew != null) {
      // Keep the outgoing messages still during the fade. Only rewind
      // if the session change was interrupted and the list survived.
      _busy = true;
      widget.onNew!();
      if (!_still) await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;
      _busy = false;
    }
    if (!mounted) return;
    _pull.animateBack(0, duration: Duration(milliseconds: _still ? 0 : (_side ? 155 : 200)),
        curve: _side ? Curves.easeInCubic : Curves.easeOutCubic)
        .whenCompleteOrCancel(() {
          if (mounted && _pull.isDismissed && _edge.isShowing) _edge.hide();
        });
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    // Use the navigator overlay so neither the toolbar nor the keyboard
    // inset applied to the message list clips the sync indicator.
    return OverlayPortal(
      controller: _edge,
      overlayChildBuilder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: Listenable.merge([_pull, _pulse]),
            builder: (context, _) {
              final color = _result == false ? Theme.of(context).colorScheme.error : ink;
              final opacity = 1 - .42 * math.pow(math.sin(math.pi * _pulse.value), 2);
              return Align(
                alignment: Alignment.topRight,
                child: FractionallySizedBox(
                  alignment: Alignment.topRight,
                  heightFactor: _pull.value,
                  child: SizedBox(
                    key: const ValueKey('sync-edge'),
                    width: 3,
                    child: ColoredBox(color: color.withValues(alpha: opacity)),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      child: _gestures(ink),
    );
  }

  Widget _gestures(Color ink) {
    return Listener(
      onPointerDown: _down,
      onPointerCancel: (e) { if (e.pointer == _pointer) _finish(false); },
      onPointerUp: (e) { if (e.pointer == _pointer) _finish(true); },
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: {
          if (widget.onSync != null)
            _LeftDrag: GestureRecognizerFactoryWithHandlers<_LeftDrag>(
              _LeftDrag.new,
              (drag) {
                drag.onStart = (_) => drag._started = true;
                drag.onUpdate = (d) => _move(-d.delta.dx, true);
              },
            ),
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_pull, _pulse]),
          child: NotificationListener<ScrollNotification>(
            onNotification: _scroll, child: widget.child,
          ),
          builder: (context, child) {
            final raw = _pull.value;
            final p = _ready && (_pointer != null || _busy) ? 1.0 : math.min(raw, 1.0);
            final lift = 82 * math.min(raw, 1.0) +
                0.5 * _threshold * math.max(0.0, raw - 1);
            final offset = _side || _still ? 0.0 : -lift;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: Transform.translate(
                offset: Offset(0, offset), child: child,
              )),
              if (p > 0 && !_side)
                Positioned(
                  bottom: widget.bottom + 10, left: 0, right: 0,
                  child: IgnorePointer(child: Opacity(
                    opacity: math.min(1.0, p * 2),
                    child: Column(children: [
                      Transform.scale(
                        scale: _still ? 1 : .65 + .35 * p,
                        child: CustomPaint(size: const Size.square(44),
                          painter: _Ring(ink, p, _still)),
                      ),
                      const SizedBox(height: 5),
                      Text(widget.label, style: TextStyle(
                        color: ink, fontSize: 12, fontWeight: FontWeight.w500)),
                    ]),
                  )),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.ink, this.p, this.still);
  final Color ink;
  final double p;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    const circle = Rect.fromLTWH(1, 1, 42, 42);
    final pen = Paint()..strokeWidth = 2..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawOval(circle, pen..color = ink.withValues(alpha: .18));
    canvas.drawArc(circle, 0, -2 * math.pi * p, false, pen..color = ink);
    if (p == 1) canvas.drawOval(circle, Paint()..color = ink);
    canvas.translate(22, 22);
    if (!still) canvas.rotate(p * 2 * math.pi);
    canvas.scale(26 / 120);
    canvas.translate(-60, -60);
    canvas.drawPath(cortexFace(openness: still ? 1 : 1 - .9 * math.sin(math.pi * p)),
        Paint()..color = p == 1 ? (ink.computeLuminance() > .5 ? Colors.black : Colors.white) : ink);
  }

  @override
  bool shouldRepaint(_Ring old) => old.p != p || old.ink != ink || old.still != still;
}
