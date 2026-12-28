part of '../viewer.dart';

/// Only the media layer is sampled. Buttons and captions must never feed
/// their own foreground color back into the next measurement.
class _PhotoPreview extends StatefulWidget {
  const _PhotoPreview(this.file, this.controls);

  final File file;
  final Widget Function(_PhotoPreviewState) controls;

  @override
  State<_PhotoPreview> createState() => _PhotoPreviewState();
}

class _PhotoPreviewState extends State<_PhotoPreview> {
  final _media = GlobalKey();
  final _labels = <IconData, GlobalKey>{};
  final _colors = <IconData, Color>{};
  bool _pending = false;
  bool _dirty = false;
  Timer? _timer;

  Widget shareCaption(String text) => FittedBox(
    key: _labels.putIfAbsent(Icons.share, () => GlobalKey()),
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, overflow: TextOverflow.visible,
        style: TextStyle(color: _colors[Icons.share])),
  );

  Widget caption(IconData icon, String text) => FittedBox(
    key: _labels.putIfAbsent(icon, () => GlobalKey()),
    fit: BoxFit.scaleDown,
    child: Text(text, style: TextStyle(
      fontSize: 12,
      color: _colors[icon] ?? CortexGlass.ink,
    )),
  );

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Coalesce motion updates and always take a final sample after settling.
  void _schedule() {
    _dirty = true;
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _dirty = false;
      try {
        await _measure();
      } finally {
        if (mounted) {
          _timer = Timer(const Duration(milliseconds: 80), () {
            _pending = false;
            if (_dirty) {
              _schedule();
              WidgetsBinding.instance.ensureVisualUpdate();
            }
          });
        }
      }
    });
  }

  Future<void> _measure() async {
    final layer = _media.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (layer == null || !layer.hasSize || layer.size.isEmpty) return;
    const ratio = .2;
    final regions = <IconData, Rect>{};
    for (final entry in _labels.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final origin = layer.globalToLocal(box.localToGlobal(Offset.zero));
      regions[entry.key] = (origin & box.size).intersect(Offset.zero & layer.size);
    }
    final file = widget.file;
    final frame = await layer.toImage(pixelRatio: ratio);
    try {
      final bytes = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (!mounted || file != widget.file || bytes == null) return;
      final changes = <IconData, Color>{};
      for (final entry in regions.entries) {
        final rect = entry.value;
        if (rect.isEmpty) continue;
        var sum = 0.0;
        var count = 0;
        for (var y = (rect.top * ratio).floor(); y < rect.bottom * ratio; y++) {
          for (var x = (rect.left * ratio).floor(); x < rect.right * ratio; x++) {
            final i = (y * frame.width + x) * 4;
            sum += .299 * bytes.getUint8(i) + .587 * bytes.getUint8(i + 1)
                + .114 * bytes.getUint8(i + 2);
            count++;
          }
        }
        if (count == 0) continue;
        var brightness = sum / count;
        if (entry.key == Icons.share) {
          // Account for the translucent fill above the photo.
          final bg = AppColors.background;
          final fill = 255 * (.299 * bg.r + .587 * bg.g + .114 * bg.b);
          brightness = .68 * fill + .32 * brightness;
        }
        final color = brightness >= 127.5 ? Colors.black : Colors.white;
        if (_colors[entry.key] != color) changes[entry.key] = color;
      }
      if (changes.isNotEmpty) setState(() => _colors.addAll(changes));
    } finally {
      frame.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    _schedule();
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          key: _media,
          child: ColoredBox(
            color: AppColors.background,
            child: MediaGlow(
              frame: Image.file(widget.file, fit: BoxFit.cover, excludeFromSemantics: true),
              child: PhotoZoom(image: FileImage(widget.file), onChange: _schedule),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: widget.controls(this),
          ),
        ),
      ],
    );
  }
}
