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
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      BackButton(onPressed: busy ? () {} : () => _show(false)),
                      Expanded(
                        child: Text(
                          l.actionCamera,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: l.cancel,
                        icon: const Icon(Icons.close),
                        onPressed: busy ? null : () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .52)
                        .clamp(150.0, 560.0)
                        .toDouble(),
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: ColoredBox(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: _preview(l, duration),
                      ),
                    ),
                  ),
                  if (issue == 'save') Text(l.requestFailed),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    children: [
                      if (photo != null) ...[
                        TextButton(
                          onPressed: busy ? null : () => _show(true),
                          child: Text(l.retry),
                        ),
                        FilledButton(
                          onPressed: busy ? null : _confirm,
                          child: Text(l.confirm),
                        ),
                      ] else ...[
                        if (widget.video)
                          IconButton(
                            tooltip: l.featureVideoShort,
                            icon: const Icon(Icons.videocam_outlined),
                            onPressed: busy || !camera
                                ? null
                                : () async {
                                    camera = false;
                                    _changeCamera();
                                    await pending;
                                    if (mounted && !camera) {
                                      _exit(widget.record);
                                    }
                                  },
                          ),
                        if (widget.images)
                          IconButton.filled(
                            iconSize: 38,
                            tooltip: l.actionCamera,
                            onPressed:
                                busy || controller == null || issue != null
                                ? null
                                : _capture,
                            icon: const Icon(Icons.camera_alt_outlined),
                          ),
                        if (camera &&
                            lenses.map((d) => d.lensDirection).toSet().length >
                                1)
                          IconButton(
                            tooltip: l.switchCamera,
                            icon: const Icon(Icons.cameraswitch_outlined),
                            onPressed: busy
                                ? null
                                : () {
                                    lens = lenses
                                        .firstWhere(
                                          (d) => d.lensDirection != lens,
                                        )
                                        .lensDirection;
                                    _changeCamera();
                                  },
                          ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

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
      child: Center(child: CameraPreview(current)),
    );
  }

  void _exit(VoidCallback action) {
    Navigator.pop(context);
    action();
  }
}
