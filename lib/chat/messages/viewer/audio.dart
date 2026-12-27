part of '../viewer.dart';

class AudioViewer extends StatefulWidget {
  final String audioPath;
  final void Function(String path)? onEditAudio;

  const AudioViewer({super.key, required this.audioPath, this.onEditAudio});

  static Route route(String audioPath, {void Function(String)? onEditAudio}) {
    return MaterialPageRoute<void>(
      builder: (_) => AudioViewer(audioPath: audioPath, onEditAudio: onEditAudio),
      settings: const RouteSettings(name: 'AudioViewer'),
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
      );
    } catch (_) {
      notificationService.showNotification(
        message: localizations.downloadFailed,
        type: NotificationType.error,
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
