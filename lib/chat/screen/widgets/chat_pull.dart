import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDownEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../brand/mascot.dart';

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

  @override
  State<ChatPull> createState() => _ChatPullState();
}

class _ChatPullState extends State<ChatPull> with SingleTickerProviderStateMixin {
  static const _threshold = 116.0;
  static const _extra = 54.0;
  late final _pull = AnimationController(
    vsync: this, upperBound: 1 + _extra / _threshold,
  );
  bool _ready = false;

  double _rewind(double offset) {
    if (_pointer == null || _distance <= 0) return offset;
    final used = math.min(offset, _distance);
    _move(-used);
    return offset - used;
  }

  int? _pointer;
  double _distance = 0;
  bool _busy = false;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  void _move(double delta) {
    if (_busy || _pointer == null) return;
    final armed = _ready;
    _distance = (_distance + delta).clamp(0.0, _threshold + _extra);
    // Small finger corrections after the haptic should not disarm the pull.
    _ready = _distance >= _threshold - (armed ? 12.0 : 0.0);
    _pull.value = _distance / _threshold;
    if (!armed && _ready) HapticFeedback.lightImpact();
  }

  bool _scroll(ScrollNotification n) {
    if (widget.onNew == null || n.depth != 0 || n.metrics.axis != Axis.vertical ||
        _pointer == null) {
      return false;
    }
    if (n is OverscrollNotification && n.dragDetails != null &&
        (n.overscroll > 0 || _distance > 0)) {
      _move(n.overscroll);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null) {
      if (n.metrics.extentAfter > 0) {
        if (_distance > 0) _move(n.scrollDelta ?? 0.0);
      } else if (n.metrics.outOfRange) {
        _move(-n.dragDetails!.delta.dy);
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
    _pull.reset();
    _distance = 0;
    _ready = false;
    _pointer = e.pointer;
  }

  Future<void> _finish(bool released) async {
    if (_pointer == null) return;
    _pointer = null;
    final commit = released && _ready &&
        ModalRoute.isCurrentOf(context) != false;
    if (commit && widget.onNew != null) {
      // Keep the outgoing messages still during the fade. Only rewind
      // if the session change was interrupted and the list survived.
      _busy = true;
      widget.onNew!();
      if (!_still) await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;
      _busy = false;
    }
    if (!mounted) return;
    _pull.animateBack(
      0,
      duration: Duration(milliseconds: _still ? 0 : 200),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Listener(
      onPointerDown: _down,
      onPointerCancel: (e) { if (e.pointer == _pointer) _finish(false); },
      onPointerUp: (e) { if (e.pointer == _pointer) _finish(true); },
      child: AnimatedBuilder(
        animation: _pull,
        child: NotificationListener<ScrollNotification>(
          onNotification: _scroll, child: widget.child,
        ),
        builder: (context, child) {
          final raw = _pull.value;
          final p = _ready && (_pointer != null || _busy) ? 1.0 : math.min(raw, 1.0);
          final lift = 82 * math.min(raw, 1.0) +
              0.5 * _threshold * math.max(0.0, raw - 1);
          final offset = _still ? 0.0 : -lift;
          return Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned.fill(child: Transform.translate(
              offset: Offset(0, offset), child: child,
            )),
            if (p > 0)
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
