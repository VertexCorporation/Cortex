import 'package:cortex/sheet.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/brand/icon.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../l10n/app_localizations.dart';
import '../../theme.dart';

enum Tool { pen, rectangle, eraser }

class Stroke {
  Stroke(this.tool, this.color, this.width, Offset point) : points = [point];
  final Tool tool;
  final Color color;
  final double width;
  final List<Offset> points;
}

class MarkupPainter extends CustomPainter {
  MarkupPainter(this.strokes, {this.remove = false});
  final bool remove;
  final List<Stroke> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    if (!remove) canvas.saveLayer(Offset.zero & size, Paint());
    for (final s in strokes) {
      final p = Paint()
        ..strokeWidth = s.width * size.width
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      if (s.tool == Tool.eraser) p.blendMode = BlendMode.clear;
      Offset point(int i) =>
          Offset(s.points[i].dx * size.width, s.points[i].dy * size.height);
      if (s.tool == Tool.rectangle) {
        canvas.drawRect(
          Rect.fromPoints(point(0), point(s.points.length - 1)),
          p,
        );
      } else if (s.points.length == 1) {
        canvas.drawCircle(
          point(0),
          p.strokeWidth / 2,
          p..style = PaintingStyle.fill,
        );
      } else {
        final line = Path()..moveTo(point(0).dx, point(0).dy);
        for (var i = 1; i < s.points.length; i++) {
          final a = point(i - 1), b = point(i), m = (a + b) / 2;
          line.quadraticBezierTo(a.dx, a.dy, m.dx, m.dy);
        }
        final end = point(s.points.length - 1);
        canvas.drawPath(line..lineTo(end.dx, end.dy), p);
      }
    }
    if (!remove) canvas.restore();
  }

  @override
  bool shouldRepaint(MarkupPainter old) => true;
}

Future<File> renderCopy(
  File file,
  List<Stroke> strokes, {
  double scale = 1,
  bool remove = false,
}) async {
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      final width = (source.width * scale).round().clamp(1, source.width);
      final height = (source.height * scale).round().clamp(1, source.height);
      final size = Size(width.toDouble(), height.toDouble());
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        source,
        Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.high,
      );
      if (strokes.isNotEmpty) {
        MarkupPainter(strokes, remove: remove).paint(canvas, size);
      }
      final picture = recorder.endRecording();
      try {
        final output = await picture.toImage(width, height);
        try {
          final bytes = await output.toByteData(format: ui.ImageByteFormat.png);
          final dir = await (await getTemporaryDirectory()).createTemp(
            'markup-',
          );
          return await File('${dir.path}/Cortex.png')
              .writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
        } finally {
          output.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class MarkupCanvas extends StatefulWidget {
  const MarkupCanvas(
    this.file,
    this.onChange, {
    super.key,
    this.remove = false,
  });
  final bool remove;
  final File file;
  final Future<void> Function(File) onChange;
  @override
  State<MarkupCanvas> createState() => _MarkupCanvasState();
}

class _MarkupCanvasState extends State<MarkupCanvas> {
  final strokes = <Stroke>[];
  Tool tool = Tool.pen;
  Color color = Colors.white;
  double thickness = 4;
  bool saving = false;
  double? ratio;
  @override
  void initState() {
    super.initState();
    if (widget.remove) {
      tool = Tool.eraser;
      thickness = 22;
    }
    load();
  }

  Future<void> load() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(widget.file.path);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        if (mounted) {
          setState(() => ratio = descriptor.width / descriptor.height);
        }
        descriptor.dispose();
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => ratio = 1);
    }
  }

  Future<void> save() async {
    if (saving || strokes.isEmpty) return;
    setState(() => saving = true);
    try {
      final copy = await renderCopy(
        widget.file,
        strokes,
        remove: widget.remove,
      );
      if (mounted) await widget.onChange(copy);
    } catch (_) {
      if (mounted) {
        IntrovertNotificationService.show(
          context,
          AppLocalizations.of(context)!.requestFailed,
          type: NotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> pick() async {
    var hsv = HSVColor.fromColor(color);
    final chosen = await showCortexDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(shape:CortexGlass.shape,backgroundColor:CortexGlass.dialog,
          title: Text(AppLocalizations.of(ctx)!.customColor),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(backgroundColor: hsv.toColor()),
              Slider(
                value: hsv.hue,
                max: 360,
                onChanged: (v) => refresh(() => hsv = hsv.withHue(v)),
              ),
              Slider(
                value: hsv.saturation,
                onChanged: (v) => refresh(() => hsv = hsv.withSaturation(v)),
              ),
              Slider(
                value: hsv.value,
                onChanged: (v) => refresh(() => hsv = hsv.withValue(v)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, hsv.toColor()),
              child: Text(AppLocalizations.of(ctx)!.save),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => color = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    Widget enter(Widget child, Offset from) => TweenAnimationBuilder<double>(
      duration: motion,
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: FractionalTranslation(translation: from * (1 - t), child: c),
      ),
    );
    return AbsorbPointer(
      absorbing: saving,
      child: Column(
        children: [
          enter(
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                BackButton(onPressed: () => widget.onChange(widget.file)),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: CortexGlass.fill,
                    border: Border.all(color: CortexGlass.line),
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t
                          in (widget.remove ? [Tool.eraser] : Tool.values))
                        IconButton(
                          isSelected: tool == t,
                          style: IconButton.styleFrom(
                            backgroundColor: tool == t
                                ? CortexGlass.raised
                                : Colors.transparent,
                          ),
                          icon: VertexIcon(
                            [
                              Icons.gesture,
                              Icons.crop_square,
                              Icons.auto_fix_normal,
                            ][t.index],
                          ),
                          onPressed: () => setState(() => tool = t),
                        ),
                    ],
                  ),
                ),
                Flexible(
                  child: FilledButton(
                    onPressed: strokes.isEmpty ? null : save,
                    child: FittedBox(
                      child: widget.remove
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(l.removeTool),
                              const SizedBox(width: 6),
                              const Icon(Icons.send_rounded, size: 18),
                            ])
                          : Text(l.save),
                    ),
                  ),
                ),
              ],
            ),
            const Offset(0, -.45),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (ratio != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: AspectRatio(
                      aspectRatio: ratio!,
                      child: LayoutBuilder(
                        builder: (ctx, c) {
                          Offset normalize(Offset p) => Offset(
                            (p.dx / c.maxWidth).clamp(0, 1),
                            (p.dy / c.maxHeight).clamp(0, 1),
                          );
                          return GestureDetector(
                            onPanDown: (d) => setState(
                              () => strokes.add(
                                Stroke(
                                  tool,
                                  color,
                                  thickness / c.maxWidth,
                                  normalize(d.localPosition),
                                ),
                              ),
                            ),
                            onPanUpdate: (d) => setState(
                              () => strokes.last.points.add(
                                normalize(d.localPosition),
                              ),
                            ),
                            child: ClipRect(
                              clipBehavior: Clip.antiAliasWithSaveLayer,
                              child: CustomPaint(
                                foregroundPainter: MarkupPainter(
                                  strokes,
                                  remove: widget.remove,
                                ),
                                child: Image.file(
                                  widget.file,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: enter(
                    SizedBox(
                      width: 32,
                      height: 220,
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Slider(
                          value: thickness,
                          min: 1,
                          max: 32,
                          activeColor: Colors.white,
                          onChanged: (v) => setState(() => thickness = v),
                        ),
                      ),
                    ),
                    const Offset(-1, 0),
                  ),
                ),
              ],
            ),
          ),
          enter(
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  if (widget.remove)
                    const Spacer()
                  else
                    Expanded(
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (b) => const LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [0, .10, .90, 1],
                        ).createShader(b),
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          children: [
                            IconButton(
                              onPressed: pick,
                              icon: const VertexIcon(Icons.color_lens_outlined),
                            ),
                            for (final c in [
                              Colors.white,
                              Colors.black,
                              Colors.grey,
                              Colors.red,
                              Colors.orange,
                              Colors.yellow,
                              Colors.green,
                              Colors.teal,
                              Colors.blue,
                              Colors.indigo,
                              Colors.purple,
                              Colors.pink,
                            ])
                              IconButton(
                                onPressed: () => setState(() => color = c),
                                icon: AnimatedContainer(
                                  duration: motion,
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c == color
                                          ? AppColors.action
                                          : Colors.white30,
                                      width: c == color ? 3 : 1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  IconButton.filledTonal(
                    onPressed: strokes.isEmpty
                        ? null
                        : () => setState(() => strokes.removeLast()),
                    icon: const VertexIcon(Icons.undo),
                  ),
                ],
              ),
            ),
            const Offset(0, .6),
          ),
        ],
      ),
    );
  }
}
