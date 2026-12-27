import 'package:cortex/design.dart';
import 'package:flutter/material.dart';

/// Axon snapshots the old tab during dismissal. Start the dissolve only once
/// that snapshot is released, including the first visit to a lazy tab.
class FadeIndexedStack extends StatefulWidget {
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = CortexMotion.crossFade,
    this.cover,
    this.backPreview,
    this.transient = const {},
  });
  final int index;
  final List<Widget> children;
  final Duration duration;
  final Animation<double>? cover;
  final Animation<double>? backPreview;
  final Set<int> transient;
  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with TickerProviderStateMixin {
  late int _visible = widget.index;
  final _opacity = <int, AnimationController>{};
  AnimationController _make(double value) =>
      AnimationController(vsync: this, value: value);
  @override
  void initState() {
    super.initState();
    _opacity[_visible] = _make(1);
    if (widget.backPreview != null && _visible != 0) _opacity[0] = _make(0);
    widget.cover?.addStatusListener(_settled);
  }

  void _settled(AnimationStatus status) {
    if (widget.cover?.value == 0 && _visible != widget.index) setState(_switch);
  }

  @override
  void didUpdateWidget(FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cover != oldWidget.cover) {
      oldWidget.cover?.removeStatusListener(_settled);
      widget.cover?.addStatusListener(_settled);
    }
    for (final i
        in _opacity.keys.where((i) => i >= widget.children.length).toList()) {
      _opacity.remove(i)?.dispose();
    }
    if ((widget.cover?.value ?? 0) == 0 || _visible >= widget.children.length) {
      _switch();
    }
  }

  void _switch() {
    if (_visible == widget.index) return;
    final duration = (widget.index == 0 && widget.backPreview?.value == 1) || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.duration;
    final previous = _visible;
    _visible = widget.index;
    final outgoing = _opacity[previous];
    if (outgoing != null) {
      outgoing
          .animateTo(0, duration: duration, curve: CortexMotion.dissolve)
          .then((_) {
            if (mounted &&
                previous != _visible &&
                widget.transient.contains(previous) &&
                outgoing.value == 0) {
              setState(() {
                _opacity.remove(previous)?.dispose();
              });
            }
          });
    }
    _opacity
        .putIfAbsent(_visible, () => _make(0))
        .animateTo(1, duration: duration, curve: CortexMotion.dissolve);
  }

  @override
  void dispose() {
    widget.cover?.removeStatusListener(_settled);
    for (final c in _opacity.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inactive = media.copyWith(viewInsets: EdgeInsets.zero);
    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.children.length, (i) {
        final opacity = _opacity[i];
        if (opacity == null) return const SizedBox.shrink();
        final active = i == _visible;
        return IgnorePointer(
          ignoring: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: AnimatedBuilder(
              animation: Listenable.merge([opacity, widget.backPreview]),
              builder: (_, child) {
                final p = _visible == 0 ? 0.0 : widget.backPreview?.value ?? 0.0;
                final value = i == 0 ? opacity.value + (1 - opacity.value) * p
                    : active ? opacity.value * (1 - p) : opacity.value;
                return FractionalTranslation(
                  translation: Offset(active ? p * .25 : 0, 0),
                  child: FadeTransition(opacity: AlwaysStoppedAnimation(value), child: child),
                );
              },
              child: TickerMode(
                enabled: active,
                child: MediaQuery(
                  data: active ? media : inactive,
                  child: widget.children[i],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
