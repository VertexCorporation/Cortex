import 'package:cortex/design.dart';
import 'package:cortex/brand/icon.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:shimmer/shimmer.dart';

import 'package:cortex/theme.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// A silent, paused video frame. Only visible gallery tiles own a decoder.
class ArtVideoPreview extends StatefulWidget {
  const ArtVideoPreview({super.key, required this.path});
  final String path;
  static void clearCache() => _ArtVideoPreviewState.clearFrames();

  @override
  State<ArtVideoPreview> createState() => _ArtVideoPreviewState();
}

class _ArtVideoPreviewState extends State<ArtVideoPreview> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  static final _frames = <String, Uint8List>{};
  final _boundary = GlobalKey();
  Uint8List? cached;
  static void clearFrames() => _frames.clear();

  // Some platform textures cannot be read back. Retain the paused player
  // whenever capture fails or yields a transparent buffer.
  Future<void> _capture(VideoPlayerController controller, String key) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || controller != _controller) return;
    try {
      final surface = _boundary.currentContext?.findRenderObject();
      if (surface is! RenderRepaintBoundary || surface.size.isEmpty) return;
      final image = await surface.toImage(
        pixelRatio: 256 / surface.size.longestSide,
      );
      try {
        final pixels = await image.toByteData();
        if (pixels == null || !pixels.buffer.asUint8List().any((b) => b != 0)) {
          return;
        }
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null || !mounted || controller != _controller) return;
        if (_frames.length >= 32) _frames.remove(_frames.keys.first);
        _frames[key] = bytes.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } catch (_) {
      /* Keep native video texture. */
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ArtVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _load();
  }

  Future<void> _load() async {
    _controller?.dispose();
    _controller = null;
    _failed = false;
    final uri = Uri.tryParse(widget.path);
    final remote = uri != null && ['https', 'http'].contains(uri.scheme);
    final key = widget.path;
    cached = _frames[key];
    if (cached != null) return;
    final controller = remote
        ? VideoPlayerController.networkUrl(uri)
        : VideoPlayerController.file(File(widget.path));
    _controller = controller;
    _ready = false;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) return;
      await controller.setVolume(0);
      if (!mounted || _controller != controller) return;
      final position =
          controller.value.duration > const Duration(milliseconds: 200)
          ? const Duration(milliseconds: 200)
          : Duration.zero;
      await controller.seekTo(position);
      if (!mounted || _controller != controller) return;
      setState(() => _ready = true);
      _capture(controller, key);
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() {
          _ready = false;
          _failed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CortexSwap(child:_preview(context));
  }
 Widget _preview(BuildContext context){
    final controller = _controller;
    if (cached != null) return Image.memory(cached!, fit: BoxFit.cover);
    if (_failed) return ColoredBox(color: AppColors.background);
    if (!_ready || controller == null) {
      return Shimmer.fromColors(
        enabled: !MediaQuery.disableAnimationsOf(context),
        baseColor: AppColors.shimmerBase,
        highlightColor: AppColors.shimmerHighlight,
        child: const ColoredBox(color: Colors.white),
      );
    }
    return RepaintBoundary(
      key: _boundary,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
      ),
    );
  }
}

class VideoCard extends StatelessWidget {
  const VideoCard({super.key, required this.path});
  final String path;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ArtVideoPreview(path: path),
      Center(
        child: VertexIcon(
          Icons.play_arrow_rounded,
          color: AppColors.action,
          size: 28,
        ),
      ),
    ],
  );
}
