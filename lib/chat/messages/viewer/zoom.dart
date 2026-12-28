import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Offsets are measured from the viewport center in logical pixels.
class PhotoPose {
  const PhotoPose([this.scale = 1, this.offset = Offset.zero]);

  final double scale;
  final Offset offset;

  PhotoPose zoom(double next, Offset anchor, Offset focus) =>
      PhotoPose(next, focus + (offset - anchor) * (next / scale));

  PhotoPose bounded(Size viewport, Size fitted) {
    final x = math.max(0.0, (fitted.width * scale - viewport.width) / 2);
    final y = math.max(0.0, (fitted.height * scale - viewport.height) / 2);
    return PhotoPose(scale, Offset(
      offset.dx.clamp(-x, x).toDouble(),
      offset.dy.clamp(-y, y).toDouble(),
    ));
  }

  PhotoPose settled(Size viewport, Size fitted) =>
      zoom(scale.clamp(1.0, 4.0).toDouble(), Offset.zero, Offset.zero)
          .bounded(viewport, fitted);

  // Restore the uncompressed value if a new gesture interrupts the return.
  double get rawScale {
    if (scale < 1) return 1 - (1 - scale) / (1 - 5 * (1 - scale));
    if (scale > 4) return 4 + (scale - 4) / (1 - 4 * (scale - 4));
    return scale;
  }

  static double elastic(double raw) {
    // Diminishing travel beyond either limit, continuous at 1x and 4x.
    if (raw < 1) return 1 - (1 - raw) / (1 + 5 * (1 - raw));
    if (raw > 4) return 4 + (raw - 4) / (1 + 4 * (raw - 4));
    return raw;
  }
}

class PhotoZoom extends StatefulWidget {
  const PhotoZoom({super.key, required this.image, required this.onChange});

  final ImageProvider image;
  final VoidCallback onChange;

  @override
  State<PhotoZoom> createState() => _PhotoZoomState();
}

class _PhotoZoomState extends State<PhotoZoom> with SingleTickerProviderStateMixin {
  late final _return = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 210),
  )..addListener(_tick);
  late final _listener = ImageStreamListener(_loaded);
  ImageStream? _stream;
  Size? _original;
  Size _view = Size.zero;
  Size _fit = Size.zero;
  PhotoPose _pose = const PhotoPose();
  late PhotoPose _start, _end;
  late Offset _anchor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(PhotoZoom oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.image != oldWidget.image) {
      _return.stop();
      _pose = const PhotoPose();
      _original = null;
      _resolve();
    }
  }

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream;
    stream.addListener(_listener);
  }

  void _loaded(ImageInfo info, bool synchronous) {
    final size = Size(info.image.width.toDouble(), info.image.height.toDouble());
    info.dispose();
    if (_original == size) return;
    setState(() => _original = size);
    widget.onChange();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _return.dispose();
    super.dispose();
  }

  void _show(PhotoPose pose) {
    setState(() => _pose = pose);
    widget.onChange();
  }

  void _tick() {
    final t = Curves.easeOutCubic.transform(_return.value);
    _show(PhotoPose(
      _start.scale + (_end.scale - _start.scale) * t,
      Offset.lerp(_start.offset, _end.offset, t)!,
    ));
  }

  void _begin(ScaleStartDetails details) {
    _return.stop();
    _start = _pose;
    _anchor = details.localFocalPoint - _view.center(Offset.zero);
  }

  void _update(ScaleUpdateDetails details) {
    final focus = details.localFocalPoint - _view.center(Offset.zero);
    final raw = _start.rawScale * details.scale;
    final next = _start.zoom(PhotoPose.elastic(raw), _anchor, focus);
    if (_pose.scale < 4 && next.scale >= 4) HapticFeedback.mediumImpact();
    _show(next.bounded(_view, _fit));
  }

  void _settle(ScaleEndDetails details) {
    _start = _pose;
    _end = _pose.settled(_view, _fit);
    if (_pose.scale == _end.scale && _pose.offset == _end.offset) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _show(_end);
    } else {
      _return.forward(from: 0);
    }
  }

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _return.stop();
      final focus = event.localPosition - _view.center(Offset.zero);
      final scale = _pose.scale * math.exp(-event.scrollDelta.dy / 200);
      _show(_pose.zoom(scale.clamp(1.0, 4.0).toDouble(), focus, focus)
          .bounded(_view, _fit));
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _view = constraints.biggest;
      _fit = applyBoxFit(BoxFit.contain, _original ?? _view, _view).destination;
      final pose = _pose.bounded(_view, _fit);
      return Listener(
        onPointerSignal: _scroll,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _begin,
          onScaleUpdate: _update,
          onScaleEnd: _settle,
          child: Transform.translate(
            offset: pose.offset,
            child: Transform.scale(
              scale: pose.scale,
              child: Image(image: widget.image, fit: BoxFit.contain),
            ),
          ),
        ),
      );
    },
  );
}
