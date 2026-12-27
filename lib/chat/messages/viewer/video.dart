part of '../viewer.dart';

class VideoViewer extends StatefulWidget {
  final String videoPath;
  final void Function(String path)? onEditVideo;

  const VideoViewer({super.key, required this.videoPath, this.onEditVideo});

  static Route route(String videoPath, {void Function(String)? onEditVideo}) {
    return MaterialPageRoute<void>(
      builder: (_) => VideoViewer(videoPath: videoPath, onEditVideo: onEditVideo),
      settings: const RouteSettings(name: 'VideoViewer'),
    );
  }

  @override
  State<VideoViewer> createState() => _VideoViewerState();
}

class _VideoViewerState extends State<VideoViewer>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  bool _showControls = true;
  bool _isLoading = true;
  String? _errorText;

  late TransformationController _transformationController;
  late AnimationController _animationController;
  Animation<Matrix4>? _animation;

  double _previousScale = 1.0;
  bool _didHitMinBoundary = false;
  bool _didHitMaxBoundary = false;

  static const double _minScale = 0.8;
  static const double _maxScale = 10.0;

  @override
  void initState() {
    super.initState();
    _initVideo();
    _transformationController = TransformationController();
    _animationController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 250),
        )..addListener(() {
          if (_animation != null) {
            _transformationController.value = _animation!.value;
          }
        });
  }

  Future<void> _initVideo() async {
    try {
      final source = widget.videoPath;
      final VideoPlayerController controller =
          source.startsWith('http://') || source.startsWith('https://')
          ? VideoPlayerController.networkUrl(Uri.parse(source))
          : VideoPlayerController.file(File(source));

      await controller.initialize();
      controller.setLooping(false);
      controller.addListener(_onVideoUpdate);

      if (!mounted) {
        controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorText = e.toString();
      });
    }
  }

  // PERF: Only repaint when playback state actually changes,
  // not on every frame. Called by the video controller.
  void _onVideoUpdate() {
    if (mounted && !_showControls && _controller?.value.isCompleted == true) {
      setState(() => _showControls = true);
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    _controller?.removeListener(_onVideoUpdate);
    _controller?.dispose();
    _transformationController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _onInteractionEnd(ScaleEndDetails details) {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    if (currentScale <= _minScale + 0.01) {
      _animation =
          Matrix4Tween(
            begin: _transformationController.value,
            end: Matrix4.identity(),
          ).animate(
            CurvedAnimation(
              parent: _animationController,
              curve: Curves.easeOut,
            ),
          );
      _animationController.forward(from: 0.0);
    }

    _didHitMinBoundary = false;
    _didHitMaxBoundary = false;
  }

  void _onInteractionUpdate(ScaleUpdateDetails details) {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    if (currentScale <= _minScale + 0.01 &&
        !_didHitMinBoundary &&
        _previousScale > _minScale + 0.05) {
      _didHitMinBoundary = true;
      CortexHaptics.mediumImpact();
    } else if (currentScale >= _maxScale - 0.01 &&
        !_didHitMaxBoundary &&
        _previousScale < _maxScale - 0.05) {
      _didHitMaxBoundary = true;
      CortexHaptics.mediumImpact();
    }

    if (currentScale > _minScale + 0.1) _didHitMinBoundary = false;
    if (currentScale < _maxScale - 0.1) _didHitMaxBoundary = false;

    _previousScale = currentScale;
  }

  Future<void> _seekBy(Duration offset) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final current = controller.value.position;
    final target = current + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : (target > controller.value.duration
              ? controller.value.duration
              : target);
    await controller.seekTo(bounded);
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  Timer? _hide;
  bool editing = false;
  void reveal() {
    _hide?.cancel();
    if (_controller?.value.isPlaying == true) {
      _hide = Timer(const Duration(seconds: 3), () {
        if (mounted && _controller?.value.isPlaying == true) {
          setState(() => _showControls = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final c = _controller;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: MediaGlow(
        // Both views reference the same texture, playback clock and audio.
        frame: c == null || !c.value.isInitialized || _errorText != null
            ? null
            : FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: 360 * c.value.aspectRatio,
                  height: 360,
                  child: VideoPlayer(c),
                ),
              ),
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _showControls = !_showControls);
                  reveal();
                },
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  onInteractionEnd: _onInteractionEnd,
                  onInteractionUpdate: _onInteractionUpdate,
                  minScale: _minScale,
                  maxScale: _maxScale,
                  child: Center(
                    child: _isLoading
                        ? const ActionShimmer(preview: true, color: Colors.white)
                        : _errorText != null || c == null
                        ? Text(
                            l.requestFailed,
                            style: const TextStyle(color: Colors.white),
                          )
                        : AspectRatio(
                            aspectRatio: c.value.aspectRatio,
                            child: VideoPlayer(c),
                          ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const MediaBackButton(),
                    FilledButton(
                      onPressed: editing
                          ? null
                          : () async {
                              setState(() => editing = true);
                              try {
                                await c?.pause();
                                if (context.mounted) {
                                  await _attach(context, widget.videoPath, false);
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  IntrovertNotificationService.show(
                                    context,
                                    l.requestFailed,
                                    type: NotificationType.error,
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => editing = false);
                              }
                            },
                      child: Text(l.edit),
                    ),
                  ],
                ),
              ),
              if (c != null)
                Positioned(
                  bottom: 12,
                  left: 16,
                  right: 16,
                  child: IgnorePointer(
                    ignoring: !_showControls,
                    child: AnimatedOpacity(
                      duration: CortexDesign.motion,
                      opacity: _showControls ? 1 : 0,
                      child: ValueListenableBuilder(
                        valueListenable: c,
                        builder: (context, v, _) => Material(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(25),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PlaybackSlider(playing:v.isPlaying&&!v.isBuffering,unitsPerSecond:1000*v.playbackSpeed,
                                  value: v.position.inMilliseconds
                                      .clamp(0, v.duration.inMilliseconds)
                                      .toDouble(),
                                  max: v.duration.inMilliseconds.toDouble(),
                                  activeColor: Colors.white,
                                  onChangeStart: (_) => _hide?.cancel(),
                                  onChanged: (x) =>
                                      c.seekTo(Duration(milliseconds: x.round())),
                                  onChangeEnd: (_) => reveal(),
                                ),
                                FittedBox(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _formatDuration(v.position),
                                        style: const TextStyle(
                                          color: Colors.white,
                                        ),
                                      ),
                                      IconButton(
                                        color: Colors.white,
                                        onPressed: () {
                                          _seekBy(const Duration(seconds: -10));
                                          reveal();
                                        },
                                        icon: const VertexIcon(Icons.replay_10),
                                      ),
                                      IconButton.filled(
                                        onPressed: () async {
                                          if (v.isPlaying) {
                                            await c.pause();
                                          } else {
                                            await c.play();
                                          }
                                          if (mounted) reveal();
                                        },
                                        icon: VertexIcon(
                                          v.isPlaying
                                              ? Icons.pause
                                              : Icons.play_arrow,
                                        ),
                                      ),
                                      IconButton(
                                        color: Colors.white,
                                        onPressed: () {
                                          _seekBy(const Duration(seconds: 10));
                                          reveal();
                                        },
                                        icon: const VertexIcon(Icons.forward_10),
                                      ),
                                      Text(
                                        _formatDuration(v.duration),
                                        style: const TextStyle(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
