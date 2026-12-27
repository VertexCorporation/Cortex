import 'dart:async';
import 'package:cortex/brand/icon.dart';

import 'package:camera/camera.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

/// Embedded in the active feature sheet. Never pushes a second route.
class AttachmentCamera extends StatefulWidget {
  const AttachmentCamera({
    super.key,
    required this.images,
    required this.video,
    required this.accept,
    required this.acceptVideo,
    required this.back,
    this.discover = availableCameras,
  });
  final bool images, video;
  final Future<List<CameraDescription>> Function() discover;
  final Future<bool> Function(XFile) accept;
  final Future<bool> Function(XFile) acceptVideo;
  final VoidCallback back;
  @override
  State<AttachmentCamera> createState() => _CameraState();
}

class _CameraState extends State<AttachmentCamera> with WidgetsBindingObserver {
  bool active = true, busy = false, expanded = false, recording = false;
  late bool videoMode = !widget.images && widget.video;
  CameraController? controller;
  List<CameraDescription> lenses = const [];
  CameraLensDirection lens = CameraLensDirection.back;

  String? issue;
  int generation = 0;
  Future<void> pending = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changeCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final next = state == AppLifecycleState.resumed;
    if (next == active) return;
    active = next;
    _changeCamera();
  }

  // Serialize native initialization, capture and disposal, even across
  // permission prompts and quick transitions to the background.
  void _changeCamera() {
    final ticket = ++generation;
    final previous = controller;
    controller = null;
    busy = false;
    recording = false;
    issue = null;
    if (mounted) setState(() {});
    pending = pending
        .then((_) async {
          await previous?.dispose();
          if (!mounted ||
              generation != ticket ||
              !active) {
            return;
          }
          CameraController? candidate;
          try {
            lenses = await widget.discover();
            if (generation != ticket || !mounted) return;
            if (lenses.isEmpty) throw CameraException('missing', null);
            final device = lenses.firstWhere(
              (d) => d.lensDirection == lens,
              orElse: () => lenses.first,
            );
            lens = device.lensDirection;
            candidate = CameraController(
              device,
              ResolutionPreset.high,
              enableAudio: videoMode,
            );
            await candidate.initialize();
            if (!mounted || generation != ticket) return;
            noFlash = false;
            try {
              await candidate.setFlashMode(FlashMode.off);
            } on CameraException {
              noFlash = true;
            }
            if (!mounted || generation != ticket) return;
            controller = candidate;
            candidate = null;
            controller!.addListener(_checkCamera);
            setState(() {});
          } finally {
            await candidate?.dispose();
          }
        })
        .catchError((Object error) {
          if (!mounted || generation != ticket) return;
          setState(
            () => issue = error is CameraException ? error.code : 'failed',
          );
        });
  }

  void _checkCamera() {
    if (mounted && controller?.value.hasError == true && issue == null) {
      setState(() => issue = 'failed');
    }
  }

  void _capture() {
    final current = controller;
    if (busy || current == null || !active) return;
    final ticket = generation;
    final video = videoMode;
    setState(() { busy = true; expanded = false; });
    pending = pending.then((_) async {
      if (!mounted || generation != ticket) return;
      try {
        if (video && !recording) {
          await current.startVideoRecording();
          if (mounted && ticket == generation) setState(() => recording = true);
          return;
        }
        final file = video ? await current.stopVideoRecording() : await current.takePicture();
        if (!mounted || ticket != generation) return;
        setState(() => recording = false);
        final ok = await (video ? widget.acceptVideo : widget.accept)(file);
        if (!mounted || ticket != generation) return;
        if (ok) {
          if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
        } else {
          setState(() => issue = 'save');
        }
      } catch (_) {
        if (mounted && ticket == generation) {
          setState(() { recording = current.value.isRecordingVideo; issue = 'failed'; });
        }
      } finally {
        if (mounted && ticket == generation) setState(() => busy = false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    final current = controller;
    controller = null;
    unawaited(
      pending
          .then((_) async {
            await current?.dispose();
          })
          .catchError((Object _) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final current = controller;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped || recording || busy) return;
        if (expanded) {
          setState(() => expanded = false);
        } else {
          widget.back();
        }
      },
      // The parent LiquidGlassPanel owns the only clip, including on tablets.
      child: SizedBox(
        width: double.infinity,
        height: (MediaQuery.sizeOf(context).width / .75)
            .clamp(0.0, MediaQuery.sizeOf(context).height * .82).toDouble(),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: Colors.black, child: _preview(l, duration)),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: CaptureControls(
              video: videoMode, recording: recording, expanded: expanded,
              ready: current != null && !busy && (issue == null || recording),
              onCapture: _capture,
              onBack: busy || recording ? null : widget.back,
              onMode: widget.video && widget.images && !busy && !recording ? () {
                videoMode = !videoMode;
                expanded = false;
                _changeCamera();
              } : null,
              onMore: busy || recording ? null : () => setState(() => expanded = !expanded),
              onFlash: !busy && !recording && !noFlash && current != null &&
                  lens == CameraLensDirection.back ? _toggleFlash : null,
              flash: current != null && current.value.flashMode != FlashMode.off,
              onFlip: !busy && !recording && lenses.any((d) => d.lensDirection != lens) ? () {
                lens = lenses.firstWhere((d) => d.lensDirection != lens).lensDirection;
                _changeCamera();
              } : null,
            ),
          ),
        ]),
      ),
    );
  }

  bool noFlash = false;
  Future<void> _toggleFlash() async {
    final current = controller;
    if (current == null || busy) return;
    setState(() => busy = true);
    try {
      await current.setFlashMode(
        current.value.flashMode != FlashMode.off
            ? FlashMode.off
            : videoMode ? FlashMode.torch : FlashMode.always,
      );
    } on CameraException {
      if (controller == current) noFlash = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _preview(AppLocalizations l, Duration duration) {
    if (issue != null) {
      final denied = issue!.startsWith('CameraAccess') || issue!.startsWith('AudioAccess');
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              issue == 'save' ? l.requestFailed : denied
                  ? l.cameraAccessNeeded
                  : issue == 'missing'
                  ? l.cameraMissing
                  : l.cameraBusy,
              style: const TextStyle(color: Colors.white), textAlign: TextAlign.center,
            ),
            Wrap(
              children: [
                if (denied)
                  TextButton(
                    onPressed: openAppSettings,
                    child: Text(l.settings),
                  ),
                if (issue != 'missing')
                  TextButton(onPressed: _changeCamera, child: Text(l.retry)),
              ],
            ),
          ],
        ),
      );
    }
    final current = controller;
    if (current == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return TweenAnimationBuilder<double>(
      key: ObjectKey(current),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: current.value.previewSize!.height,
            height: current.value.previewSize!.width,
            child: CameraPreview(current),
          ),
        ),
      ),
    );
  }

}
 
class CaptureControls extends StatelessWidget {
  const CaptureControls({super.key, required this.video, required this.recording,
    required this.expanded, required this.ready, required this.flash, required this.onCapture,
    this.onBack, this.onMode, this.onMore, this.onFlip, this.onFlash});
  final bool video, recording, expanded, ready, flash;
  final VoidCallback onCapture;
  final VoidCallback? onBack, onMode, onMore, onFlip, onFlash;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final m = MaterialLocalizations.of(context);
    final speed = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220);
    Widget button(String label, IconData icon, VoidCallback? tap, {Widget? glyph}) =>
        IconButton.filled(tooltip: label, onPressed: tap,
          style: IconButton.styleFrom(backgroundColor: Colors.black45, foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white38, minimumSize: const Size.square(44)),
          icon: glyph ?? VertexIcon(icon));
    return Stack(alignment: Alignment.bottomCenter, children: [
      Align(alignment: Alignment.bottomLeft, child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (onMode != null) button(video ? l.actionCamera : l.featureVideoShort,
            video ? Icons.camera_alt_outlined : Icons.videocam_outlined, onMode,
            glyph: AnimatedSwitcher(
              duration: speed,
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              child: VertexIcon(video ? Icons.camera_alt_outlined : Icons.videocam_outlined,
                  key: ValueKey(video)),
            )),
        button(m.backButtonTooltip, Icons.arrow_back, onBack),
      ])),
      Align(alignment: Alignment.bottomRight, child: TweenAnimationBuilder<double>(
        tween: Tween(end: expanded ? 1.0 : 0.0), duration: speed, curve: Curves.easeInOutCubic,
        builder: (_, t, _) => Stack(alignment: Alignment.bottomCenter, children: [
          if (t > 0) IgnorePointer(ignoring: !expanded, child: Opacity(opacity: t,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Transform.translate(offset: Offset(0, 96 * (1-t)),
                child: button(l.cameraFlash, flash ? Icons.flash_on : Icons.flash_off, onFlash)),
              Transform.translate(offset: Offset(0, 48 * (1-t)),
                child: button(l.switchCamera, Icons.cameraswitch_outlined, onFlip)),
              const SizedBox(height: 48),
            ]))),
          button(expanded ? m.closeButtonTooltip : m.moreButtonTooltip, Icons.more_horiz, onMore,
            glyph: Transform.rotate(angle: t * 1.5708, child: Stack(children: [
              Opacity(opacity: 1-t, child: const VertexIcon(Icons.more_horiz)),
              Opacity(opacity: t, child: const VertexIcon(Icons.close)),
            ]))),
        ]),
      )),
      Align(alignment: Alignment.bottomCenter, child: Semantics(
        button: true, enabled: ready, label: recording ? l.stop : video ? l.featureVideoShort : l.actionCamera,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: ready ? onCapture : null,
          child: Container(width: 76, height: 76, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            child: AnimatedContainer(duration: speed, curve: Curves.easeOutCubic,
              width: recording ? 44 : 62, height: recording ? 44 : 62,
              decoration: BoxDecoration(color: recording ? Colors.redAccent : Colors.white,
                borderRadius: BorderRadius.circular(recording ? 12 : 32))))))),
    ]);
  }
}
