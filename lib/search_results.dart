import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Keep the live scrollable and its focus tree unique. Retain just one painted
/// viewport, including any interrupted fade, while the next revision appears.
class SearchResults extends StatefulWidget {
  const SearchResults(this.revision, {super.key, required this.child})
    : sliver = false;
  const SearchResults.sliver(this.revision, {super.key, required this.child})
    : sliver = true;
  final Object revision;
  final Widget child;
  final bool sliver;
  @override
  State<SearchResults> createState() => _SearchState();
}

class _SearchState extends State<SearchResults>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 175),
  );
  final _key = GlobalKey();
  @override
  void didUpdateWidget(SearchResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision == oldWidget.revision) return;
    final frame = _key.currentContext?.findRenderObject();
    if (frame is _Frame &&
        !MediaQuery.disableAnimationsOf(context) &&
        frame.capture()) {
      _fade.forward(from: 0);
    } else {
      _fade.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) => _Boundary(
    key: _key,
    fade: _fade,
    sliver: widget.sliver,
    child: widget.child,
  );
  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }
}

class _Boundary extends SingleChildRenderObjectWidget {
  const _Boundary({
    required super.key,
    required this.fade,
    required this.sliver,
    required super.child,
  });
  final Animation<double> fade;
  final bool sliver;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      sliver ? _Sliver(fade) : _Box(fade);
}

class _Sliver extends RenderProxySliver with _Frame {
  _Sliver(this.fade);
  @override
  final Animation<double> fade;
}

class _Box extends RenderProxyBox with _Frame {
  _Box(this.fade);
  @override
  final Animation<double> fade;
}

mixin _Frame on RenderObject {
  Animation<double> get fade;
  ui.Image? _image;
  Rect _bounds = Rect.zero;
  @override
  bool get isRepaintBoundary => true;
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    fade.addListener(_tick);
  }

  void _clear() {
    _image?.dispose();
    _image = null;
  }

  void _tick() {
    if (fade.isCompleted) _clear();
    markNeedsPaint();
  }

  @override
  void detach() {
    fade.removeListener(_tick);
    _clear();
    super.detach();
  }

  bool capture() {
    final source = layer;
    if (source is! OffsetLayer || !source.attached || paintBounds.isEmpty) {
      return false;
    }
    final bounds = paintBounds;
    final frame = source.toImageSync(
      bounds,
      pixelRatio: math.min(1.5, 1440 / bounds.longestSide),
    );
    _clear();
    _image = frame;
    _bounds = bounds;
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = _image;
    if (image == null) {
      super.paint(context, offset);
      return;
    }
    final t = Curves.easeOut.transform(fade.value);
    context.pushOpacity(offset, (255 * t).round(), super.paint);
    context.canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      _bounds.shift(offset),
      Paint()..color = Color.fromRGBO(255, 255, 255, 1 - t),
    );
  }
}
