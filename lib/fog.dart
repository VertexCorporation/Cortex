import 'package:flutter/rendering.dart';
import 'package:cortex/design.dart';
// lib/fog.dart

import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';

/// Edge gradients use the nearest painted surface, including nested sheets.
class FogSurface extends InheritedWidget {
  const FogSurface({super.key, required this.color, required super.child});
  final Color color;

  /// Keep the frame outside the faded layer. ShapeBorder supplies its own
  /// inner path including stroke alignment, width and resolved corner radii.
  static Widget framed({
    required Color color,
    required ShapeBorder shape,
    required Widget child,
  }) => Builder(
    builder: (context) {
      final direction = Directionality.of(context);
      return DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(shape: shape),
        child: ClipPath(
          clipper: _Interior(shape, direction),
          child: ColoredBox(
            color: color,
            // Clipping alone hides the first and last pixels of a viewport.
            // Lay it out inside the actual stroke, including its alignment.
            child: Padding(
              padding: shape.dimensions.resolve(direction),
              child: FogSurface(color: color, child: child),
            ),
          ),
        ),
      );
    },
  );

  static Color of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FogSurface>()?.color ??
      AppColors.background;
  @override
  bool updateShouldNotify(FogSurface oldWidget) => color != oldWidget.color;
}

class _Interior extends CustomClipper<Path> {
  const _Interior(this.shape, this.direction);
  final TextDirection direction;
  final ShapeBorder shape;
  @override
  Path getClip(Size size) =>
      shape.getInnerPath(Offset.zero & size, textDirection: direction);
  @override
  bool shouldReclip(_Interior oldClipper) =>
      shape != oldClipper.shape || direction != oldClipper.direction;
}

// --- VERTICAL FOG ---
class ScrollFog extends StatelessWidget {
  final Widget child;
  final ScrollController scrollController;
  final double topFogHeight;
  final double bottomFogHeight;
  final double scrollThreshold;
  final bool showTop;
  final bool showBottom;

  const ScrollFog({
    super.key,
    required this.child,
    required this.scrollController,
    this.topFogHeight = 40.0,
    this.bottomFogHeight = 70.0,
    this.scrollThreshold = 10.0,
    this.showTop = true,
    this.showBottom = true,
  });

  @override
  Widget build(BuildContext context) => _ViewportFog(
    controller: scrollController,
    leading: showTop ? topFogHeight : 0,
    trailing: showBottom ? bottomFogHeight : 0,
    threshold: scrollThreshold,
    child: child,
  );
}

// --- HORIZONTAL FOG ---
class ScrollFogHorizontal extends StatelessWidget {
  final Widget child;
  final ScrollController scrollController;
  final double startFogWidth;
  final double endFogWidth;
  final double scrollThreshold;
  final bool showStart;
  final bool showEnd;

  const ScrollFogHorizontal({
    super.key,
    required this.child,
    required this.scrollController,
    this.startFogWidth = 20.0,
    this.endFogWidth = 40.0,
    this.scrollThreshold = 5.0,
    this.showStart = true,
    this.showEnd = true,
  });

  @override
  Widget build(BuildContext context) => _ViewportFog(
    controller: scrollController,
    leading: showStart ? startFogWidth : 0,
    trailing: showEnd ? endFogWidth : 0,
    threshold: scrollThreshold,
    child: child,
  );
}

/// Static edges are reserved for non-scrollable waveforms and hint text.
class EdgeFog extends StatelessWidget {
  final Widget child;
  final double startFogWidth;
  final double endFogWidth;
  final bool showStart;
  final bool showEnd;

  const EdgeFog({
    super.key,
    required this.child,
    this.startFogWidth = 20.0,
    this.endFogWidth = 20.0,
    this.showStart = true,
    this.showEnd = true,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final start = showStart ? startFogWidth : 0.0;
    final end = showEnd ? endFogWidth : 0.0;
    return _Mask(
      vertical: false,
      first: rtl ? end : start,
      last: rtl ? start : end,
      child: child,
    );
  }
}

/// Fade only edges with more content. Explicit ScrollFog instances retain
/// their custom offsets. Text editors and paged views manage their own clips.
class CortexScrollBehavior extends MaterialScrollBehavior {
  const CortexScrollBehavior();
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final chrome = super.buildOverscrollIndicator(context, child, details);
    final controller = details.controller;
    if (controller == null ||
        controller is PageController ||
        context.findAncestorWidgetOfExactType<EditableText>() != null ||
        context.findAncestorWidgetOfExactType<ScrollFog>()?.scrollController ==
            controller ||
        context
                .findAncestorWidgetOfExactType<ScrollFogHorizontal>()
                ?.scrollController ==
            controller ||
        context.findAncestorWidgetOfExactType<EdgeFog>() != null) {
      return chrome;
    }
    return _ViewportFog(controller: controller, child: chrome);
  }
}

class _ViewportFog extends StatefulWidget {
  const _ViewportFog({
    required this.controller,
    required this.child,
    this.leading = 18,
    this.trailing = 18,
    this.threshold = 2,
  });
  final ScrollController controller;
  final double leading, trailing, threshold;
  final Widget child;

  @override
  State<_ViewportFog> createState() => _ViewportFogState();
}

class _ViewportFogState extends State<_ViewportFog> {
  bool vertical = true;
  Offset widths = Offset.zero;
  bool queued = false;
  bool _rtl = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    schedule();
  }

  void schedule() {
    if (queued) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (!mounted) return;
      final positions = widget.controller.positions;
      final p = positions.length == 1 ? positions.single : null;
      var next = Offset.zero;
      var axis = vertical;
      if (p != null &&
          p.hasContentDimensions &&
          p.hasPixels &&
          p.maxScrollExtent > p.minScrollExtent) {
        axis = p.axis == Axis.vertical;
        final reverse = axisDirectionIsReversed(p.axisDirection);
        final before = p.extentBefore > widget.threshold;
        final after = p.extentAfter > widget.threshold;
        // Scroll direction controls which edge has hidden content. Reading
        // direction independently maps logical start/end to physical edges.
        final rtl = !axis && _rtl;
        final first = rtl ? widget.trailing : widget.leading;
        final last = rtl ? widget.leading : widget.trailing;
        next = Offset(
          (reverse ? after : before) ? first : 0,
          (reverse ? before : after) ? last : 0,
        );
      }
      if (next != widths || vertical != axis) {
        setState(() {
          widths = next;
          vertical = axis;
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(schedule);
    schedule();
  }

  @override
  void didUpdateWidget(_ViewportFog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(schedule);
      widget.controller.addListener(schedule);
    }
    schedule();
  }

  @override
  void dispose() {
    widget.controller.removeListener(schedule);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (event) {
          if (event.depth == 0) schedule();
          return false;
        },
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(end: widths),
          duration: CortexMotion.of(context, CortexMotion.fade),
          curve: CortexMotion.dissolve,
          builder: (context, value, child) => _Mask(
            vertical: vertical,
            first: value.dx,
            last: value.dy,
            child: child!,
          ),
          child: widget.child,
        ),
      );
}

/// Only attenuate the content alpha. The surface (even translucent glass)
/// and any border painted around it are never tinted or overpainted.
class _Mask extends SingleChildRenderObjectWidget {
  const _Mask({
    required this.vertical,
    required this.first,
    required this.last,
    required super.child,
  });
  final bool vertical;
  final double first, last;
  @override
  RenderObject createRenderObject(BuildContext context) => RenderScrollFog._(this);

  @override
  void updateRenderObject(BuildContext context, RenderScrollFog renderObject) {
    renderObject._update(this);
  }

  // Capture geometry only. The render object must not retain old children.
  ShaderCallback get shader => _gradient(vertical, first, last);
  static ShaderCallback _gradient(bool vertical, double first, double last) =>
      (bounds) {
        final length = vertical ? bounds.height : bounds.width;
        final a = length > 0 ? (first / length).clamp(0.0, .5) : 0.0;
        final b = length > 0 ? (last / length).clamp(0.0, .5) : 0.0;
        return LinearGradient(
          begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
          end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
          colors: [
            if (a > 0) ...[Colors.transparent, const Color(0x66000000)],
            Colors.black,
            Colors.black,
            if (b > 0) ...[const Color(0x66000000), Colors.transparent],
          ],
          stops: [
            if (a > 0) ...[0, a * .4],
            a,
            1 - b,
            if (b > 0) ...[1 - b * .4, 1],
          ],
        ).createShader(bounds);
      };
}

/// Avoid creating a composited mask layer for a list that fits. Keep the
/// render object mounted so changes never reparent the scrollable or editor.
class RenderScrollFog extends RenderShaderMask {
  RenderScrollFog._(_Mask mask)
    : _widths = Offset(mask.first, mask.last),
      _vertical = mask.vertical,
      super(shaderCallback: mask.shader, blendMode: BlendMode.dstIn);

  Offset _widths;
  bool _vertical;
  @visibleForTesting
  Offset get edgeWidths => _widths;
  bool get active => _widths != Offset.zero;

  void _update(_Mask mask) {
    final next = Offset(mask.first, mask.last);
    if (next == _widths && _vertical == mask.vertical) return;
    final wasActive = active;
    _widths = next;
    _vertical = mask.vertical;
    shaderCallback = mask.shader;
    if (wasActive != active) markNeedsCompositingBitsUpdate();
  }

  @override
  bool get alwaysNeedsCompositing => active && super.alwaysNeedsCompositing;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (active) {
      super.paint(context, offset);
    } else {
      layer = null;
      if (child != null) context.paintChild(child!, offset);
    }
  }
}
