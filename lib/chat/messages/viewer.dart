import 'package:cortex/glass.dart';
import 'package:cortex/space/store.dart';
import 'package:cortex/security/media_vault.dart';
import 'package:cortex/chat/screen/widgets/playback_slider.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// viewer.dart

import 'dart:io';
import 'dart:ui' as ui;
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

part 'viewer/video.dart';
part 'viewer/audio.dart';

/// Paint a muted copy behind the media without affecting gestures or zoom.
class MediaGlow extends StatelessWidget {
  const MediaGlow({super.key, required this.frame, required this.child});
  final Widget? frame;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (frame != null)
        IgnorePointer(child: ExcludeSemantics(child: ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34, tileMode: TileMode.clamp),
            child: frame!,
          ),
        ))),
      if (frame != null)
        IgnorePointer(child: ColoredBox(color: AppColors.background.withValues(alpha: .48))),
      child,
    ],
  );
}

class MediaBackButton extends StatelessWidget {
  const MediaBackButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () => Navigator.pop(context),
    style: IconButton.styleFrom(
      shape: const CircleBorder(),
      minimumSize: const Size.square(44),
      backgroundColor: AppColors.background.withValues(alpha: .68),
      foregroundColor: CortexGlass.ink,
      side: BorderSide(color: CortexGlass.ink.withValues(alpha: .26)),
    ),
    icon: const VertexIcon(Icons.arrow_back),
  );
}

class PhotoViewer extends StatefulWidget {
  final File imageFile;

  /// Optional callback invoked when the user taps the edit button.
  /// Receives the image file so the caller can inject it into the input field.
  final void Function(File imageFile)? onEditImage;

  final Future<File> Function(File)? onSaveCopy;

  const PhotoViewer({super.key, required this.imageFile, this.onEditImage, this.onSaveCopy});

  static Route route(File imageFile, {void Function(File)? onEditImage, Future<File> Function(File)? onSaveCopy}) {
    return MaterialPageRoute<void>(
      builder: (_) => PhotoViewer(imageFile: imageFile, onEditImage: onEditImage, onSaveCopy: onSaveCopy),
      settings: const RouteSettings(name: 'PhotoViewer'),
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
  static const double _maxScale = 4.0;

  @override
  void initState() {
    super.initState();
    _owner = MediaVault.owner;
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

    if (currentScale <= 1 || currentScale > _maxScale) {
      final target = Matrix4.identity();
      if (currentScale > _maxScale) {
        final ratio = _maxScale / currentScale;
        final source = _transformationController.value;
        target.setEntry(0, 0, _maxScale);
        target.setEntry(1, 1, _maxScale);
        target.setEntry(0, 3, source.entry(0, 3) * ratio);
        target.setEntry(1, 3, source.entry(1, 3) * ratio);
      }
      _animation =
          Matrix4Tween(
            begin: _transformationController.value,
            end: target,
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

  late final String _owner;

  Future<void> _accept(File file) async {
    if (!mounted) return;
    if (file.path == current.path) {
      setState(() => drawing = false);
      return;
    }
    if (MediaVault.owner != _owner) throw StateError('Account changed');
    final send = drawing && removing;
    if (send && mainScreenKey.currentState == null) throw StateError('No chat');
    final save = widget.onSaveCopy;
    final copy = save != null
        ? await save(file)
        : send ? await SpaceStore.savePng(file, _owner) : file;
    if (!mounted || MediaVault.owner != _owner || ModalRoute.of(context)?.isCurrent != true) return;
    _transformationController.value = Matrix4.identity();
    setState(() {
      current = copy;
      drawing = false;
      removing = false;
    });
    if (send) {
      final main = mainScreenKey.currentState;
      if (main == null) return;
      final prompt = AppLocalizations.of(context)!.removeSelectionPrompt;
      Navigator.of(context).popUntil((route) => route.isFirst);
      main.startNewConversation(attachment: copy, imageAttachment: true, removalPrompt: prompt);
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
    await _accept(next);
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
    final ink = CortexGlass.ink;
    final shape = StadiumBorder(
      side: BorderSide(color: CortexGlass.line),
    );
    final button = FilledButton.styleFrom(
      foregroundColor: ink, backgroundColor: AppColors.background.withValues(alpha: .68),
      shape: shape, side: shape.side, padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size(44, 44),
    );
    Widget action(IconData icon, String label, VoidCallback tap) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: InkWell(
          onTap: busy ? null : tap,
          borderRadius: BorderRadius.circular(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipOval(
              child: BackdropFilter(
                filter: CortexGlass.blur,
                child: Container(
                  width: 48, height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: CortexGlass.fill, shape: BoxShape.circle,
                    border: Border.all(color: CortexGlass.line),
                  ),
                  child: VertexIcon(icon, size: 22, color: ink),
                ),
              ),
            ),
            const SizedBox(height: 7),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label,
              style: TextStyle(fontSize: 12, color: ink))),
          ]),
        ),
      ),
    );
    return PopScope(
      canPop: !drawing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && drawing) setState(() => drawing = false);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: MediaGlow(
          frame: drawing ? null : Image.file(current, fit: BoxFit.cover, excludeFromSemantics: true),
          child: Theme(
            data: Theme.of(context).copyWith(
              filledButtonTheme: FilledButtonThemeData(style: button),
              iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(
                backgroundColor: AppColors.background.withValues(alpha: .68), foregroundColor: ink,
                shape: shape, side: shape.side,
              )),
            ),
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
                          _accept,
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
                              maxScale: _maxScale + .28,
                              alignment: Alignment.center,
                              boundaryMargin: const EdgeInsets.all(180),
                              onInteractionStart: (_) => _animationController.stop(),
                              child: Center(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.file(current, fit: BoxFit.contain),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.topCenter,
                              child: Row(
                                children: [
                                  const MediaBackButton(),
                                  const Spacer(),
                                  PopupMenuButton<int>(
                                    key: const ValueKey('media-more'),
                                    padding: EdgeInsets.zero,
                                    child: Container(
                                      width: 44, height: 44,
                                      alignment: Alignment.center,
                                      decoration: ShapeDecoration(color: AppColors.background.withValues(alpha: .68), shape: shape),
                                      child: VertexIcon(Icons.more_vert, color: ink),
                                    ),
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
                                  const SizedBox(width: 6),
                                  IconButton.filledTonal(
                                    key: const ValueKey('media-download'),
                                    style: IconButton.styleFrom(
                                      fixedSize: const Size.square(44),
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.standard,
                                    ),
                                    onPressed: () => perform(download),
                                    icon: const VertexIcon(Icons.download_outlined),
                                  ),
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    key: const ValueKey('media-share'),
                                    width: (MediaQuery.sizeOf(context).width * .22).clamp(56.0, 100.0).toDouble(), child: FilledButton(
                                      style: button,
                                      onPressed: () => perform(share),
                                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(l.share, maxLines: 1, overflow: TextOverflow.visible)),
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
                              Center(child: ActionShimmer(preview: true, color: ink)),
                          ],
                        ),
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
