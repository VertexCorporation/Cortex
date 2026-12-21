import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// viewer.dart

import 'dart:io';
import 'dart:async';

import '../../main.dart' show mainScreenKey;
import '../../sheet.dart';
import 'markup.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../app.dart';
import '../../darkener.dart';

import 'package:cortex/l10n/app_localizations.dart';
import 'package:path/path.dart' as path;

import '../../notifications/introvert.dart';
import '../../theme.dart';
import '../../appbar.dart';
import '../../server/credits.dart';

import 'package:audioplayers/audioplayers.dart';

import '../screen/widgets/wave.dart';

class PhotoViewer extends StatefulWidget {
  final File imageFile;

  /// Optional callback invoked when the user taps the edit button.
  /// Receives the image file so the caller can inject it into the input field.
  final void Function(File imageFile)? onEditImage;

  const PhotoViewer({super.key, required this.imageFile, this.onEditImage});

  static Route route(File imageFile, {void Function(File)? onEditImage}) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      opaque: false,
      barrierDismissible: false,
      pageBuilder: (_, _, _) =>
          PhotoViewer(imageFile: imageFile, onEditImage: onEditImage),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(animation);
        final scaleAnim = Tween<double>(
          begin: 0.90,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        return FadeTransition(
          opacity: fadeAnim,
          child: ScaleTransition(scale: scaleAnim, child: child),
        );
      },
      settings: const RouteSettings(name: 'PhotoViewer'),
      barrierColor: Colors.black.withValues(alpha: 0.5),
    );
  }

  @override
  PhotoViewerState createState() => PhotoViewerState();
}

class PhotoViewerState extends State<PhotoViewer>
    with SingleTickerProviderStateMixin {
  late TransformationController _transformationController;
  late AnimationController _animationController;
  Animation<Matrix4>? _animation;

  // Track previous scale to detect boundary hits for haptic feedback
  double _previousScale = 1.0;
  bool _didHitMinBoundary = false;
  bool _didHitMaxBoundary = false;

  static const double _minScale = 0.8;
  static const double _maxScale = 10.0;

  @override
  void initState() {
    super.initState();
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

  @override
  void dispose() {
    _transformationController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  /// Snaps back to identity ONLY when scale is back to (or below) 1.0.
  void _onInteractionEnd(ScaleEndDetails details) {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    if (currentScale <= _minScale + 0.01) {
      // Snap back to identity when user zoomed back out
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
    // If zoomed in, image stays wherever the user left it — no snap-back.

    // Reset boundary hit trackers
    _didHitMinBoundary = false;
    _didHitMaxBoundary = false;
  }

  void _onInteractionUpdate(ScaleUpdateDetails details) {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    // Haptic feedback when hitting zoom boundaries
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

    // Reset flags when moving away from boundaries
    if (currentScale > _minScale + 0.1) _didHitMinBoundary = false;
    if (currentScale < _maxScale - 0.1) _didHitMaxBoundary = false;

    _previousScale = currentScale;
  }

  late File current = widget.imageFile;
  bool drawing = false, removing = false;
  bool busy = false;

  Future<void> perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        IntrovertNotificationService.show(
          context,
          AppLocalizations.of(context)!.requestFailed,
          type: NotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resize() async {
    final scale = await showPreferencePanel<double>(
      context,
      AppLocalizations.of(context)!.resizeTool,
      (ctx) => Wrap(
        children: [
          for (final n in [25, 50, 75, 100])
            TextButton(
              onPressed: () => Navigator.pop(ctx, n / 100),
              child: Text('$n%'),
            ),
        ],
      ),
    );
    if (scale == null) return;
    final next = await renderCopy(current, [], scale: scale);
    if (mounted) setState(() => current = next);
  }

  Future<void> share() async {
    final box = context.findRenderObject() as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(current.path)],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> download() async {
    final result = await GallerySaver.saveImage(current.path);
    if (!mounted) return;
    final l = AppLocalizations.of(context)!;
    IntrovertNotificationService.show(
      context,
      result == true ? l.downloadSuccess : l.downloadFailed,
      type: result == true ? NotificationType.success : NotificationType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : CortexDesign.motion;
    Widget action(IconData icon, String label, VoidCallback tap) => Expanded(
      child: InkWell(
        onTap: tap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: Colors.white12,
              child: VertexIcon(icon, size: 21, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !drawing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && drawing) setState(() => drawing = false);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Theme(
          data: ThemeData.dark(useMaterial3: true),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: AnimatedSwitcher(
                duration: duration,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .045),
                      end: Offset.zero,
                    ).animate(a),
                    child: c,
                  ),
                ),
                child: drawing
                    ? MarkupCanvas(
                        current,
                        (file) => setState(() {
                          current = file;
                          drawing = false;
                        }),
                        remove: removing,
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          InteractiveViewer(
                            transformationController: _transformationController,
                            onInteractionEnd: _onInteractionEnd,
                            onInteractionUpdate: _onInteractionUpdate,
                            minScale: _minScale,
                            maxScale: _maxScale,
                            child: Image.file(current, fit: BoxFit.contain),
                          ),
                          Align(
                            alignment: Alignment.topCenter,
                            child: Row(
                              children: [
                                IconButton.filledTonal(
                                  onPressed: () => Navigator.pop(context),
                                  icon: const VertexIcon(Icons.arrow_back),
                                ),
                                const Spacer(),
                                PopupMenuButton<int>(
                                  icon: const VertexIcon(Icons.more_vert),
                                  onSelected: (i) {
                                    if (i == 0) {
                                      perform(resize);
                                    } else {
                                      perform(download);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 0,
                                      child: Text(l.resizeTool),
                                    ),
                                    PopupMenuItem(
                                      value: 1,
                                      child: Text(l.download),
                                    ),
                                  ],
                                ),
                                IconButton.filledTonal(
                                  onPressed: () => perform(download),
                                  icon: const VertexIcon(Icons.download_outlined),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.black,
                                    ),
                                    onPressed: () => perform(share),
                                    child: FittedBox(child: Text(l.share)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Row(
                              children: [
                                action(
                                  Icons.edit_outlined,
                                  l.edit,
                                  () => perform(
                                    () => _attach(context, current.path, true),
                                  ),
                                ),
                                action(
                                  Icons.gesture,
                                  l.markupTool,
                                  () => setState(() {
                                    drawing = true;
                                    removing = false;
                                  }),
                                ),
                                action(
                                  Icons.aspect_ratio,
                                  l.resizeTool,
                                  () => perform(resize),
                                ),
                                action(
                                  Icons.auto_fix_normal,
                                  l.removeTool,
                                  () => setState(() {
                                    drawing = true;
                                    removing = true;
                                  }),
                                ),
                              ],
                            ),
                          ),
                          if (busy)
                            const Center(child: ActionShimmer(preview: true, color: Colors.white)),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _attach(BuildContext context, String source, bool image) async {
  final main = mainScreenKey.currentState;
  if (main == null) throw StateError('No chat');
  final dir = await (await getTemporaryDirectory()).createTemp('chat-edit-');
  final uri = Uri.tryParse(source);
  final remote = uri != null && ['https', 'http'].contains(uri.scheme);
  final extension = path.extension(remote ? uri.path : source);
  final file = File(
    '${dir.path}/media${extension.isEmpty ? (image ? ".png" : ".mp4") : extension}',
  );
  if (remote) {
    final client = HttpClient();
    try {
      final response = await (await client.getUrl(uri)).close();
      if (response.statusCode != 200) {
        throw const HttpException('Media unavailable');
      }
      await response.pipe(file.openWrite());
    } finally {
      client.close(force: true);
    }
  } else {
    await File(source).copy(file.path);
  }
  if (!context.mounted ||
      !main.mounted ||
      ModalRoute.of(context)?.isCurrent != true) {
    return;
  }
  Navigator.of(context).popUntil((route) => route.isFirst);
  main.startNewConversation(attachment: file, imageAttachment: image);
}

class VideoViewer extends StatefulWidget {
  final String videoPath;
  final void Function(String path)? onEditVideo;

  const VideoViewer({super.key, required this.videoPath, this.onEditVideo});

  static Route route(String videoPath, {void Function(String)? onEditVideo}) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      opaque: false,
      barrierDismissible: false,
      pageBuilder: (_, _, _) =>
          VideoViewer(videoPath: videoPath, onEditVideo: onEditVideo),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(animation);
        final scaleAnim = Tween<double>(
          begin: 0.94,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        return FadeTransition(
          opacity: fadeAnim,
          child: ScaleTransition(scale: scaleAnim, child: child),
        );
      },
      settings: const RouteSettings(name: 'VideoViewer'),
      barrierColor: Colors.black.withValues(alpha: 0.6),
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
      backgroundColor: Colors.black,
      body: SafeArea(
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
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const VertexIcon(Icons.arrow_back),
                  ),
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
                              Slider(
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
    );
  }
}

class AudioViewer extends StatefulWidget {
  final String audioPath;
  final void Function(String path)? onEditAudio;

  const AudioViewer({super.key, required this.audioPath, this.onEditAudio});

  static Route route(String audioPath, {void Function(String)? onEditAudio}) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      opaque: false,
      barrierDismissible: false,
      pageBuilder: (_, _, _) =>
          AudioViewer(audioPath: audioPath, onEditAudio: onEditAudio),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(animation);
        final scaleAnim = Tween<double>(
          begin: 0.94,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        return FadeTransition(
          opacity: fadeAnim,
          child: ScaleTransition(scale: scaleAnim, child: child),
        );
      },
      settings: const RouteSettings(name: 'AudioViewer'),
      barrierColor: Colors.black.withValues(alpha: 0.6),
    );
  }

  @override
  State<AudioViewer> createState() => _AudioViewerState();
}

class _AudioViewerState extends State<AudioViewer> {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _initAudio();
  }

  Future<void> _initAudio() async {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
        });
      }
    });

    await _audioPlayer.setSourceDeviceFile(widget.audioPath);
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _downloadAudio(AppLocalizations localizations) async {
    final notificationService = Provider.of<IntrovertNotificationService>(
      context,
      listen: false,
    );
    try {
      final tempDir = await getTemporaryDirectory();
      final baseName = 'cortex-audio';
      final ext = path.extension(widget.audioPath);
      int i = 0;
      late File localFile;
      while (true) {
        final fileName = i == 0 ? '$baseName$ext' : '$baseName-$i$ext';
        localFile = File(path.join(tempDir.path, fileName));
        if (!(await localFile.exists())) {
          break;
        }
        i++;
      }
      await File(widget.audioPath).copy(localFile.path);
      // Depending on gallery_saver_plus capabilities, it might not support audio
      // Fallback to notification that it's saved in temp/cache
      notificationService.showNotification(
        message: localizations.downloadSuccess,
        type: NotificationType.success,
        bottomOffset: 0.1,
      );
    } catch (_) {
      notificationService.showNotification(
        message: localizations.downloadFailed,
        type: NotificationType.error,
        bottomOffset: 0.1,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.of(context).size;

    final bool hasCredits =
        (context.watch<CreditsManager>().totalCreditsNotifier.value ?? 0) > 0;
    final bool showEditButton = hasCredits && widget.onEditAudio != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Darkener.getDarkenedOverlayStyle(factor: 0.85),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: Colors.black.withValues(alpha: 0.8)),

            // Top Bar and Bottom Bar overlays
            SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // --- Top Bar: Close & Edit bubbles ---
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenSize.width * 0.04,
                      vertical: screenSize.height * 0.01,
                    ),
                    child: Row(
                      mainAxisAlignment: showEditButton
                          ? MainAxisAlignment.spaceBetween
                          : MainAxisAlignment.center,
                      children: [
                        AppBarButton(
                          onTap: () => Navigator.of(context).pop(),
                          size: screenSize.width * 0.11,
                          child: VertexIcon(
                            Icons.close,
                            color: AppColors.primaryColor.inverted,
                            size: CortexDesign.icon,
                          ),
                        ),
                        if (showEditButton)
                          AppBarButton(
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onEditAudio?.call(widget.audioPath);
                            },
                            size: screenSize.width * 0.11,
                            child: SvgPicture.asset(
                              'assets/icons/edit.svg',
                              width: CortexDesign.icon,
                              height: CortexDesign.icon,
                              colorFilter: ColorFilter.mode(
                                AppColors.primaryColor.inverted,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Center Content
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Waveform Visualizer
                        WaveformVisualizer(simulatePlaying: _isPlaying),
                        SizedBox(height: screenSize.height * 0.05),

                        // Play/Stop Button
                        GestureDetector(
                          onTap: () {
                            if (_isPlaying) {
                              _audioPlayer.pause();
                            } else {
                              _audioPlayer.resume();
                            }
                          },
                          child: _isPlaying
                              ? SvgPicture.asset(
                                  'assets/icons/stop.svg',
                                  width: CortexDesign.icon,
                                  height: CortexDesign.icon,
                                  colorFilter: const ColorFilter.mode(
                                    Colors.white,
                                    BlendMode.srcIn,
                                  ),
                                )
                              : VertexIcon(
                                  Icons.play_circle_fill_rounded,
                                  color: Colors.white,
                                  size: CortexDesign.icon,
                                ),
                        ),
                      ],
                    ),
                  ),

                  // --- Bottom actions ---
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18, top: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        GestureDetector(
                          onTap: () async {
                            await SharePlus.instance.share(
                              ShareParams(files: [XFile(widget.audioPath)]),
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const VertexIcon(
                                size: CortexDesign.icon,
                                Icons.share_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                localizations.share,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _downloadAudio(localizations),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const VertexIcon(
                                size: CortexDesign.icon,
                                Icons.download_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                localizations.download,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
