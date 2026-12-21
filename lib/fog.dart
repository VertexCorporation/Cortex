// lib/fog.dart

import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';

/// Edge gradients use the nearest painted surface, including nested sheets.
class FogSurface extends InheritedWidget {
  const FogSurface({super.key, required this.color, required super.child});
  final Color color;
  static Color of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FogSurface>()?.color ??
      AppColors.background;
  @override
  bool updateShouldNotify(FogSurface oldWidget) => color != oldWidget.color;
}

/// The one fog recipe shared by every fog widget in this file: solid
/// [fogColor] at [begin], softened to fully transparent at [end] with the
/// same easing stops. A single definition keeps the vertical, horizontal
/// and static edge fogs from ever drifting apart visually.
BoxDecoration _fogDecoration(
  Color fogColor,
  AlignmentGeometry begin,
  AlignmentGeometry end,
) {
  return BoxDecoration(
    gradient: LinearGradient(
      begin: begin,
      end: end,
      // Non-linear gradient for smoother "fog" feel
      stops: const [0.0, 0.4, 1.0],
      colors: [
        fogColor,
        fogColor.withValues(alpha: 0.8),
        fogColor.withValues(alpha: 0),
      ],
    ),
  );
}

// --- VERTICAL FOG ---
class ScrollFog extends StatefulWidget {
  final Widget child;
  final ScrollController scrollController;
  final double topFogHeight;
  final double bottomFogHeight;
  final double scrollThreshold;
  final bool showTop;
  final bool showBottom;
  final Color? color;

  const ScrollFog({
    super.key,
    required this.child,
    required this.scrollController,
    this.topFogHeight = 40.0,
    this.bottomFogHeight = 70.0,
    this.scrollThreshold = 10.0,
    this.showTop = true,
    this.showBottom = true,
    this.color,
  });

  @override
  State<ScrollFog> createState() => _ScrollFogState();
}

class _ScrollFogState extends State<ScrollFog> with TickerProviderStateMixin {
  late final AnimationController _topController;
  late final AnimationController _bottomController;
  late final Animation<double> _topOpacity;
  late final Animation<double> _bottomOpacity;

  bool _isTopVisible = false;
  bool _isBottomVisible = false;

  @override
  void initState() {
    super.initState();

    _topController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _bottomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _topOpacity = CurvedAnimation(
      parent: _topController,
      curve: Curves.easeOut,
    );
    _bottomOpacity = CurvedAnimation(
      parent: _bottomController,
      curve: Curves.easeOut,
    );

    widget.scrollController.addListener(_updateFogVisibility);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFogVisibility());
  }

  @override
  void didUpdateWidget(covariant ScrollFog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollController != oldWidget.scrollController) {
      oldWidget.scrollController.removeListener(_updateFogVisibility);
      widget.scrollController.addListener(_updateFogVisibility);
      _updateFogVisibility();
    }
    if (widget.showTop != oldWidget.showTop ||
        widget.showBottom != oldWidget.showBottom) {
      _updateFogVisibility();
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_updateFogVisibility);
    _topController.dispose();
    _bottomController.dispose();
    super.dispose();
  }

  void _updateFogVisibility() {
    if (!mounted) return;
    final controller = widget.scrollController;

    if (!controller.hasClients) {
      if (_isTopVisible) {
        _isTopVisible = false;
        _topController.reverse();
      }
      if (_isBottomVisible) {
        _isBottomVisible = false;
        _bottomController.reverse();
      }
      return;
    }

    if (controller.positions.length > 1) return;

    final position = controller.position;
    final bool hasDimensions = position.hasContentDimensions;

    final bool shouldShowTop =
        widget.showTop &&
        hasDimensions &&
        position.pixels > widget.scrollThreshold;

    final bool shouldShowBottom =
        widget.showBottom &&
        hasDimensions &&
        position.maxScrollExtent > 0 &&
        position.pixels < position.maxScrollExtent - widget.scrollThreshold;

    if (_isTopVisible != shouldShowTop) {
      _isTopVisible = shouldShowTop;
      if (shouldShowTop) {
        // Start from 0.1 to give immediate feedback, then fade to 1.0
        _topController.forward(from: 0.1);
      } else {
        _topController.reverse();
      }
    }

    if (_isBottomVisible != shouldShowBottom) {
      _isBottomVisible = shouldShowBottom;
      if (shouldShowBottom) {
        _bottomController.forward(from: 0.1);
      } else {
        _bottomController.reverse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fogColor = widget.color ?? FogSurface.of(context);
    return Stack(
      children: [
        // 1. Content defines the stack size
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _updateFogVisibility(),
            );
            return false;
          },
          child: widget.child,
        ),

        // 2. Top Fog Overlay
        if (widget.showTop)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: widget.topFogHeight,
            child: AnimatedBuilder(
              animation: _topOpacity,
              builder: (context, child) {
                // If opacity is effectively zero, don't paint
                if (_topOpacity.value <= 0.01) return const SizedBox.shrink();
                return Opacity(opacity: _topOpacity.value, child: child);
              },
              child: IgnorePointer(
                child: Container(
                  decoration: _fogDecoration(
                    fogColor,
                    Alignment.topCenter,
                    Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),

        // 3. Bottom Fog Overlay
        if (widget.showBottom)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: widget.bottomFogHeight,
            child: AnimatedBuilder(
              animation: _bottomOpacity,
              builder: (context, child) {
                if (_bottomOpacity.value <= 0.01) {
                  return const SizedBox.shrink();
                }
                return Opacity(opacity: _bottomOpacity.value, child: child);
              },
              child: IgnorePointer(
                child: Container(
                  decoration: _fogDecoration(
                    fogColor,
                    Alignment.bottomCenter,
                    Alignment.topCenter,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// --- HORIZONTAL FOG ---
class ScrollFogHorizontal extends StatefulWidget {
  final Widget child;
  final ScrollController scrollController;
  final double startFogWidth;
  final double endFogWidth;
  final double scrollThreshold;
  final bool showStart;
  final bool showEnd;
  final double edgeOverflow;
  final Color? color;

  const ScrollFogHorizontal({
    super.key,
    required this.child,
    required this.scrollController,
    this.startFogWidth = 20.0,
    this.endFogWidth = 40.0,
    this.scrollThreshold = 5.0,
    this.showStart = true,
    this.showEnd = true,
    this.edgeOverflow = 0.0,
    this.color,
  });

  @override
  State<ScrollFogHorizontal> createState() => _ScrollFogHorizontalState();
}

class _ScrollFogHorizontalState extends State<ScrollFogHorizontal>
    with TickerProviderStateMixin {
  late final AnimationController _startController;
  late final AnimationController _endController;
  late final Animation<double> _startOpacity;
  late final Animation<double> _endOpacity;

  bool _isStartVisible = false;
  bool _isEndVisible = false;

  @override
  void initState() {
    super.initState();
    _startController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _endController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _startOpacity = CurvedAnimation(
      parent: _startController,
      curve: Curves.easeOut,
    );
    _endOpacity = CurvedAnimation(
      parent: _endController,
      curve: Curves.easeOut,
    );

    widget.scrollController.addListener(_updateFogVisibility);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFogVisibility());
  }

  @override
  void didUpdateWidget(covariant ScrollFogHorizontal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollController != oldWidget.scrollController) {
      oldWidget.scrollController.removeListener(_updateFogVisibility);
      widget.scrollController.addListener(_updateFogVisibility);
      _updateFogVisibility();
    }
    if (widget.showStart != oldWidget.showStart ||
        widget.showEnd != oldWidget.showEnd) {
      _updateFogVisibility();
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_updateFogVisibility);
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  void _updateFogVisibility() {
    if (!mounted) return;
    final controller = widget.scrollController;

    if (!controller.hasClients) {
      if (_isStartVisible) {
        _isStartVisible = false;
        _startController.reverse();
      }
      if (_isEndVisible) {
        _isEndVisible = false;
        _endController.reverse();
      }
      return;
    }

    if (controller.positions.length > 1) return;
    final position = controller.position;

    final bool shouldShowStart =
        widget.showStart && position.pixels > widget.scrollThreshold;

    final bool shouldShowEnd =
        widget.showEnd &&
        position.maxScrollExtent > 0 &&
        position.pixels < position.maxScrollExtent - widget.scrollThreshold;

    if (_isStartVisible != shouldShowStart) {
      _isStartVisible = shouldShowStart;
      if (shouldShowStart) {
        _startController.forward(from: 0.1);
      } else {
        _startController.reverse();
      }
    }

    if (_isEndVisible != shouldShowEnd) {
      _isEndVisible = shouldShowEnd;
      if (shouldShowEnd) {
        _endController.forward(from: 0.1);
      } else {
        _endController.reverse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overflow = widget.edgeOverflow;
    final fogColor = widget.color ?? FogSurface.of(context);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        if (widget.showStart)
          Positioned(
            // Use negative position to extend fog beyond widget bounds
            left: -overflow,
            top: 0,
            bottom: 0,
            width: widget.startFogWidth + overflow,
            child: AnimatedBuilder(
              animation: _startOpacity,
              builder: (context, child) {
                if (_startOpacity.value <= 0.01) return const SizedBox.shrink();
                return Opacity(opacity: _startOpacity.value, child: child);
              },
              child: IgnorePointer(
                child: Container(
                  decoration: _fogDecoration(
                    fogColor,
                    Alignment.centerLeft,
                    Alignment.centerRight,
                  ),
                ),
              ),
            ),
          ),
        if (widget.showEnd)
          Positioned(
            // Use negative position to extend fog beyond widget bounds
            right: -overflow,
            top: 0,
            bottom: 0,
            width: widget.endFogWidth + overflow,
            child: AnimatedBuilder(
              animation: _endOpacity,
              builder: (context, child) {
                if (_endOpacity.value <= 0.01) return const SizedBox.shrink();
                return Opacity(opacity: _endOpacity.value, child: child);
              },
              child: IgnorePointer(
                child: Container(
                  decoration: _fogDecoration(
                    fogColor,
                    Alignment.centerRight,
                    Alignment.centerLeft,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// --- STATIC EDGE FOG ---
/// Horizontal edge fog for content that does not scroll, e.g. the live
/// dictation waveform: fixed gradient strips on the left and/or right edge
/// of [child]'s box that dissolve it into [color] (the capsule background
/// by default). Unlike the scroll fogs above, visibility is not tied to a
/// [ScrollController] — the strips are painted whenever [child] is, so
/// they simply ride along with whatever entrance/exit animation the
/// caller already gives [child]. Both strips are pointer-transparent and
/// the stack clips hard, so the fog never takes part in hit testing and
/// never extends past [child]'s bounds.
class EdgeFog extends StatelessWidget {
  final Widget child;
  final double startFogWidth;
  final double endFogWidth;
  final bool showStart;
  final bool showEnd;
  final Color? color;

  /// Optional strip keys. Consumers that mount a second [EdgeFog] in the
  /// same subtree — the composer's placeholder fog versus the dictation
  /// wave's — disambiguate their strips for tests; the defaults keep the
  /// shared 'fog_start'/'fog_end' pair.
  final Key? startStripKey;
  final Key? endStripKey;

  const EdgeFog({
    super.key,
    required this.child,
    this.startFogWidth = 20.0,
    this.endFogWidth = 20.0,
    this.showStart = true,
    this.showEnd = true,
    this.color,
    this.startStripKey,
    this.endStripKey,
  });

  @override
  Widget build(BuildContext context) {
    final fogColor = color ?? FogSurface.of(context);
    return Stack(
      // Unlike [ScrollFogHorizontal] there is no edge overflow: the strips
      // sit flush inside [child]'s box and the hard clip keeps them there.
      clipBehavior: Clip.hardEdge,
      children: [
        child,
        if (showStart)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: startFogWidth,
            child: IgnorePointer(
              child: DecoratedBox(
                key: startStripKey ?? const ValueKey('fog_start'),
                decoration: _fogDecoration(
                  fogColor,
                  Alignment.centerLeft,
                  Alignment.centerRight,
                ),
              ),
            ),
          ),
        if (showEnd)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: endFogWidth,
            child: IgnorePointer(
              child: DecoratedBox(
                key: endStripKey ?? const ValueKey('fog_end'),
                decoration: _fogDecoration(
                  fogColor,
                  Alignment.centerRight,
                  Alignment.centerLeft,
                ),
              ),
            ),
          ),
      ],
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
    return _AdaptiveFog(
      controller: controller,
      direction: details.direction,
      child: chrome,
    );
  }
}

class _AdaptiveFog extends StatefulWidget {
  const _AdaptiveFog({
    required this.controller,
    required this.direction,
    required this.child,
  });
  final ScrollController controller;
  final AxisDirection direction;
  final Widget child;
  @override
  State<_AdaptiveFog> createState() => _AdaptiveFogState();
}

class _AdaptiveFogState extends State<_AdaptiveFog> {
  bool start = false, end = false;
  void update() {
    if (!mounted || widget.controller.positions.length != 1) return;
    final position = widget.controller.position;
    if (!position.hasContentDimensions || !position.hasPixels) return;
    final a = position.extentBefore > 2, b = position.extentAfter > 2;
    if (start != a || end != b) {
      setState(() {
        start = a;
        end = b;
      });
    }
  }

  void bind() {
    widget.controller.addListener(update);
    WidgetsBinding.instance.addPostFrameCallback((_) => update());
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(_AdaptiveFog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(update);
      bind();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vertical = axisDirectionToAxis(widget.direction) == Axis.vertical;
    final reverse = axisDirectionIsReversed(widget.direction);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        if (event.depth == 0) update();
        return false;
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          for (final top in [true, false])
            if (top != reverse ? start : end)
              Positioned(
                top: !vertical || top ? 0 : null,
                bottom: !vertical || !top ? 0 : null,
                left: vertical || top ? 0 : null,
                right: vertical || !top ? 0 : null,
                width: vertical ? null : 18,
                height: vertical ? 18 : null,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: _fogDecoration(
                      FogSurface.of(context).withValues(alpha: .86),
                      vertical
                          ? (top ? Alignment.topCenter : Alignment.bottomCenter)
                          : (top
                                ? Alignment.centerLeft
                                : Alignment.centerRight),
                      vertical
                          ? (top ? Alignment.bottomCenter : Alignment.topCenter)
                          : (top
                                ? Alignment.centerRight
                                : Alignment.centerLeft),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
