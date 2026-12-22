import 'dart:async';
import 'dart:typed_data';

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
    required this.record,
    required this.back,
    this.discover = availableCameras,
  });
  final bool images, video;
  final Future<List<CameraDescription>> Function() discover;
  final Future<bool> Function(XFile) accept;
  final VoidCallback record, back;
  @override
  State<AttachmentCamera> createState() => _CameraState();
}

class _CameraState extends State<AttachmentCamera> with WidgetsBindingObserver {
  bool camera = true, active = true, busy = false;
  CameraController? controller;
  List<CameraDescription> lenses = const [];
  CameraLensDirection lens = CameraLensDirection.back;
  XFile? photo;
  Uint8List? bytes;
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
    if (camera && photo == null) _changeCamera();
  }

  // Serialize native initialization, capture and disposal, even across
  // permission prompts and quick transitions to the background.
  void _changeCamera() {
    final ticket = ++generation;
    final previous = controller;
    controller = null;
    busy = false;
    issue = null;
    if (mounted) setState(() {});
    pending = pending
        .then((_) async {
          await previous?.dispose();
          if (!mounted ||
              generation != ticket ||
              !active ||
              !camera ||
              photo != null) {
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
              enableAudio: false,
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
    if (busy || current == null) return;
    final ticket = generation;
    setState(() => busy = true);
    pending = pending.then((_) async {
      try {
        final file = await current.takePicture();
        if (!mounted || ticket != generation) return;
        final data = await file.readAsBytes();
        if (!mounted || ticket != generation) return;
        photo = file;
        bytes = data;
        _changeCamera();
      } catch (_) {
        if (mounted && ticket == generation) {
          setState(() {
            busy = false;
            issue = 'failed';
          });
        }
      }
    });
  }

  Future<void> _confirm() async {
    if (busy || photo == null) return;
    setState(() => busy = true);
    try {
      if (await widget.accept(photo!)) {
        if (mounted) Navigator.pop(context);
        return;
      }
    } catch (_) {
      // Preserve the preview and the existing draft on storage failures.
    }
    if (mounted) {
      setState(() {
        busy = false;
        issue = 'save';
      });
    }
  }

  void _show(bool value) {
    if (!value) {
      widget.back();
      return;
    }
    camera = value;
    photo = null;
    bytes = null;
    _changeCamera();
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
    return PopScope(
      canPop: !camera && !busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && camera && !busy) _show(false);
      },
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: AspectRatio(
            aspectRatio: .75,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(44),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _preview(l, duration),
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.bottomLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.video && photo == null)
                                  _control(
                                    l.featureVideoShort,
                                    Icons.videocam_outlined,
                                    () async {
                                      camera = false;
                                      _changeCamera();
                                      await pending;
                                      if (mounted && !camera) {
                                        _exit(widget.record);
                                      }
                                    },
                                  ),
                                _control(
                                  MaterialLocalizations.of(context)
                                      .backButtonTooltip,
                                  Icons.arrow_back,
                                  () => _show(false),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (photo == null && controller != null) ...[
                                  if (lens == CameraLensDirection.back &&
                                      !noFlash)
                                    Semantics(
                                      toggled:
                                          controller!.value.flashMode ==
                                          FlashMode.always,
                                      child: _control(
                                        l.cameraFlash,
                                        controller!.value.flashMode ==
                                                FlashMode.always
                                            ? Icons.flash_on
                                            : Icons.flash_off,
                                        _toggleFlash,
                                      ),
                                    ),
                                  if (lenses
                                          .map((d) => d.lensDirection)
                                          .toSet()
                                          .length >
                                      1)
                                    _control(
                                      l.switchCamera,
                                      Icons.cameraswitch_outlined,
                                      () {
                                        lens = lenses
                                            .firstWhere(
                                              (d) => d.lensDirection != lens,
                                            )
                                            .lensDirection;
                                        _changeCamera();
                                      },
                                    ),
                                ],
                                _control(
                                  l.cancel,
                                  Icons.close,
                                  () => Navigator.pop(context),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: photo != null
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (issue == 'save')
                                        Text(l.requestFailed),
                                      _control(
                                        l.retry,
                                        Icons.refresh,
                                        () => _show(true),
                                      ),
                                      _control(
                                        l.confirm,
                                        Icons.check,
                                        _confirm,
                                      ),
                                    ],
                                  )
                                : widget.images
                                ? Semantics(
                                    button: true,
                                    label: l.actionCamera,
                                    child: Material(
                                      color: Colors.black45,
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap:
                                            busy ||
                                                controller == null ||
                                                issue != null
                                            ? null
                                            : _capture,
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: CircleAvatar(
                                            radius: 28,
                                            backgroundColor: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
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
    );
  }

  bool noFlash = false;
  Future<void> _toggleFlash() async {
    final current = controller;
    if (current == null || busy) return;
    setState(() => busy = true);
    try {
      await current.setFlashMode(
        current.value.flashMode == FlashMode.always
            ? FlashMode.off
            : FlashMode.always,
      );
    } on CameraException {
      if (controller == current) noFlash = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _control(String label, IconData icon, VoidCallback callback) =>
      IconButton.filled(
        tooltip: label,
        icon: Icon(icon),
        onPressed: busy ? null : callback,
        style: IconButton.styleFrom(
          backgroundColor: Colors.black45,
          foregroundColor: Colors.white,
          minimumSize: const Size.square(40),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      );

  Widget _preview(AppLocalizations l, Duration duration) {
    if (bytes != null) {
      return Image.memory(bytes!, fit: BoxFit.contain, cacheWidth: 1280);
    }
    if (issue != null) {
      final denied = issue!.startsWith('CameraAccess');
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              denied
                  ? l.cameraAccessNeeded
                  : issue == 'missing'
                  ? l.cameraMissing
                  : l.cameraBusy,
              textAlign: TextAlign.center,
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

  void _exit(VoidCallback action) {
    Navigator.pop(context);
    action();
  }
}
