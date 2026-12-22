import 'package:flutter/material.dart';

/// Interpolate between player samples, never more than one sample interval
/// ahead during buffering. Only the slider paints on animation frames.
class PlaybackSlider extends StatefulWidget {
  const PlaybackSlider({
    super.key,
    required this.value,
    required this.playing,
    required this.unitsPerSecond,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.max = 1,
    this.min = 0,
    this.activeColor,
    this.inactiveColor,
    this.seeking = false,
  });
  final double min, max, value, unitsPerSecond;
  final bool playing, seeking;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart, onChangeEnd;
  final Color? activeColor, inactiveColor;
  @override
  State<PlaybackSlider> createState() => _PlaybackSliderState();
}

class _PlaybackSliderState extends State<PlaybackSlider>
    with SingleTickerProviderStateMixin {
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
  );
  double? _drag;
  bool _reduce = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _sync(true);
  }

  @override
  void didUpdateWidget(PlaybackSlider old) {
    super.didUpdateWidget(old);
    final changed =
        old.playing != widget.playing ||
        old.seeking != widget.seeking ||
        old.max != widget.max;
    if (changed ||
        old.value != widget.value ||
        old.unitsPerSecond != widget.unitsPerSecond) {
      _sync(changed || widget.value < old.value);
    }
  }

  void _sync(bool snap) {
    if (_drag != null) return;
    final v = widget.value, rate = widget.unitsPerSecond;
    if (_reduce ||
        !widget.playing ||
        widget.seeking ||
        rate <= 0 ||
        v >= widget.max) {
      _position.value = v;
      return;
    }
    if (snap || (_position.value - v).abs() > rate * .14) _position.value = v;
    final target = (v + rate * 1.1).clamp(widget.min, widget.max);
    final ms = ((target - v) * 1000 / rate).round().clamp(1, 1100);
    _position.animateTo(target, duration: Duration(milliseconds: ms));
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _position,
      builder: (_, child) => Slider(
        min: widget.min,
        max: widget.max,
        value: (_drag ?? _position.value).clamp(widget.min, widget.max),
        activeColor: widget.activeColor,
        inactiveColor: widget.inactiveColor,
        onChangeStart: (v) {
          _drag = v;
          _position.stop();
          widget.onChangeStart?.call(v);
        },
        onChanged: (v) {
          setState(() => _drag = v);
          widget.onChanged(v);
        },
        onChangeEnd: (v) {
          _drag = null;
          _position.value = v;
          widget.onChangeEnd?.call(v);
        },
      ),
    ),
  );
}
