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
      }
    }
    _previous = plain;
    return _WordFade(
      clock: timeline.clock,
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
  final ValueNotifier<double> clock;
  final List<_Run> runs;
  final String next;
  const _WordFade({
    required this.clock,
    required this.runs,
    required this.next,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWordFade(clock, runs, next);

  @override
  void updateRenderObject(BuildContext context, _RenderWordFade renderObject) {
    renderObject.update(clock, runs, next);
  }
}

class _RenderWordFade extends RenderProxyBox {
  ValueNotifier<double> _clock;
  List<_Run> _runs;
  String _next;
  final _boxes = <({ui.TextBox box, double birth})>[];

  _RenderWordFade(this._clock, this._runs, this._next);

  void update(ValueNotifier<double> clock, List<_Run> runs, String next) {
    if (_clock != clock) {
      if (attached) _clock.removeListener(markNeedsPaint);
      _clock = clock;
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

    // Preflight the received next word at the same width, direction and
    // scale. Pending text is never added to selection, semantics or paint.
    if (_next.isNotEmpty && constraints.hasBoundedWidth &&
        paragraph.childCount == 0) {
      final probe = TextPainter(
        text: TextSpan(style: paragraph.text.style, children: [
          paragraph.text,
          TextSpan(text: _next),
        ]),
        textDirection: paragraph.textDirection,
        textScaler: paragraph.textScaler,
      )..layout(maxWidth: constraints.maxWidth);
      if (probe.height > size.height) {
        size = constraints.constrain(Size(size.width, probe.height));
      }
      probe.dispose();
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
    if (_boxes.isEmpty || child!.needsCompositing) {
      super.paint(context, offset);
      return;
    }
    final canvas = context.canvas;
    canvas.saveLayer(offset & size, Paint());
    super.paint(context, offset);
    final mask = Paint()..blendMode = BlendMode.dstOut;
    for (final entry in _boxes) {
      final t = ((_clock.value - entry.birth) / RevealTimeline.fadeMilliseconds)
          .clamp(0.0, 1.0);
      if (t >= 1) continue;
      final rect = entry.box.toRect().shift(offset);
      final left = entry.box.direction == TextDirection.ltr;
      // A slight leading edge within each incoming batch, with no translation.
      final start = Curves.easeOut.transform((t * 1.18).clamp(0.0, 1.0));
      final end = Curves.easeOut.transform(((t - .14) / .86).clamp(0.0, 1.0));
      mask.shader = ui.Gradient.linear(
        left ? rect.centerLeft : rect.centerRight,
        left ? rect.centerRight : rect.centerLeft,
        [Colors.white.withValues(alpha: 1 - start), Colors.white.withValues(alpha: 1 - end)],
      );
      canvas.drawRect(rect, mask);
    }
    canvas.restore();
  }
}
