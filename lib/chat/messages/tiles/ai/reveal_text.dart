import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'reveal_timeline.dart';

/// The real paragraph shapes, lays out and paints the text exactly once.
/// A short opacity trail changes neither the glyph origins nor their advances.
class RevealText extends StatefulWidget {
  final InlineSpan text;
  final RevealTimeline timeline;
  final bool anticipateWrap;

  const RevealText({
    super.key,
    required this.text,
    required this.timeline,
    this.anticipateWrap = false,
  });

  @override
  State<RevealText> createState() => _RevealTextState();
}

typedef _Run = ({int start, int end, double birth});

class _RevealTextState extends State<RevealText> {
  int _generation = -1;
  String _previous = '';
  final _runs = <_Run>[];

  @override
  Widget build(BuildContext context) {
    final timeline = widget.timeline;
    final plain = widget.text.toPlainText(includeSemanticsLabels: false);
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_generation != timeline.generation) {
      _runs.clear();
      _previous = '';
      _generation = timeline.generation;
    }
    final now = timeline.clock.value;
    if (reduced || timeline.isSettled) {
      _runs.clear();
    } else {
      _runs.removeWhere((run) => now - run.birth >= RevealTimeline.fadeMilliseconds);
      if (plain.startsWith(_previous)) {
        if (plain.length > _previous.length) {
          _runs.add((start: _previous.length, end: plain.length, birth: now));
        }
      } else {
        // Markdown can replace delimiters with styled spans or a widget.
        // Keep the unchanged prefix, never fade the whole paragraph again.
        var prefix = 0;
        while (prefix < _previous.length && prefix < plain.length &&
            plain.codeUnitAt(prefix) == _previous.codeUnitAt(prefix)) {
          prefix++;
        }
        _runs.removeWhere((run) => run.end > prefix);
        if (plain.length > prefix) {
          _runs.add((start: prefix, end: plain.length, birth: now));
        }
      }
    }
    _previous = plain;
    return _WordFade(
      timeline: timeline,
      length: plain.length,
      runs: List.of(_runs),
      next: widget.anticipateWrap && !reduced ? timeline.layoutHint : '',
      child: RichText(
        text: widget.text,
        textScaler: MediaQuery.textScalerOf(context),
        selectionRegistrar: SelectionContainer.maybeOf(context),
        selectionColor: DefaultSelectionStyle.of(context).selectionColor,
      ),
    );
  }
}

class _WordFade extends SingleChildRenderObjectWidget {
  final RevealTimeline timeline;
  final int length;
  final List<_Run> runs;
  final String next;
  const _WordFade({
    required this.timeline,
    required this.length,
    required this.runs,
    required this.next,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWordFade(timeline, length, runs, next);

  @override
  void updateRenderObject(BuildContext context, _RenderWordFade renderObject) {
    renderObject.update(timeline, length, runs, next);
  }
}

class _RenderWordFade extends RenderProxyBox {
  RevealTimeline _timeline;
  int _length;
  ValueNotifier<double> get _clock => _timeline.clock;
  List<_Run> _runs;
  String _next;
  final _boxes = <({ui.TextBox box, double birth})>[];

  _RenderWordFade(this._timeline, this._length, this._runs, this._next);

  void update(RevealTimeline timeline, int length, List<_Run> runs, String next) {
    _length = length;
    if (_timeline != timeline) {
      if (attached) _clock.removeListener(markNeedsPaint);
      _timeline = timeline;
      if (attached) _clock.addListener(markNeedsPaint);
    }
    _runs = runs;
    _next = next;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clock.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _clock.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _boxes.clear();
    final paragraph = child;
    if (paragraph is! RenderParagraph) return;

    // Reuse the shaped paragraph. Only measure the bounded suffix, never
    // a second copy of the entire response. Last laid-out block owns the edge.
    if (constraints.hasBoundedWidth && _length > 0) {
      final caret = paragraph.getOffsetForCaret(TextPosition(offset: _length), Rect.zero);
      final rtl = paragraph.textDirection == TextDirection.rtl;
      final room = rtl ? caret.dx : constraints.maxWidth - caret.dx;
      final em = paragraph.textScaler.scale(paragraph.text.style?.fontSize ?? 16);
      _timeline.nearLineEnd = room < 8 * em;
      if (_next.isNotEmpty && paragraph.childCount == 0) {
        final probe = TextPainter(
          text: TextSpan(style: paragraph.text.style, text: _next.trimRight().isEmpty ? 'M' : _next),
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
        )..layout();
        if (_next == '\n' || probe.width > room) {
          size = constraints.constrain(Size(size.width, size.height + probe.height));
        }
        probe.dispose();
      }
    }
    for (final run in _runs) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: run.start, extentOffset: run.end),
        boxHeightStyle: ui.BoxHeightStyle.max,
      );
      for (final box in boxes) {
        if (box.right > box.left) _boxes.add((box: box, birth: run.birth));
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Embedded platform layers must never be flattened into the text mask.
    if (_boxes.isEmpty || _timeline.isSettled) {
      super.paint(context, offset);
      return;
    }
    // A selection handle or an inline widget can put the paragraph on
    // separate layers. A canvas saveLayer cannot mask those descendants.
    if (child!.needsCompositing) {
      _paintLayers(context, offset, 0);
      return;
    }
    final canvas = context.canvas;
    canvas.saveLayer(offset & size, Paint());
    super.paint(context, offset);
    final mask = Paint()..blendMode = BlendMode.dstOut;
    for (final entry in _boxes) {
      final rect = entry.box.toRect().shift(offset);
      mask.shader = _shader(entry, rect);
      canvas.drawRect(rect, mask);
    }
    canvas.restore();
  }

  void _paintLayers(PaintingContext context, Offset offset, int index) {
    if (index >= _boxes.length) {
      super.paint(context, offset);
      return;
    }
    final entry = _boxes[index];
    final rect = entry.box.toRect();
    context.pushLayer(
      ShaderMaskLayer(
        shader: _shader(entry, Offset.zero & rect.size),
        maskRect: rect.shift(offset),
        blendMode: BlendMode.dstOut,
      ),
      (context, offset) => _paintLayers(context, offset, index + 1),
      offset,
    );
  }

  ui.Shader _shader(({ui.TextBox box, double birth}) entry, Rect rect) {
    final t = ((_clock.value - entry.birth) / RevealTimeline.fadeMilliseconds)
        .clamp(0.0, 1.0);
    final left = entry.box.direction == TextDirection.ltr;
    final start = Curves.easeInOut.transform((t * 1.18).clamp(0.0, 1.0));
    final end = Curves.easeInOut.transform(((t - .14) / .86).clamp(0.0, 1.0));
    return ui.Gradient.linear(
      left ? rect.centerLeft : rect.centerRight,
      left ? rect.centerRight : rect.centerLeft,
      [Colors.white.withValues(alpha: 1 - start), Colors.white.withValues(alpha: 1 - end)],
    );
  }
}
