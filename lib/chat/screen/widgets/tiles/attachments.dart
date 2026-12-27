part of '../tiles.dart';

// --- UNIVERSAL ATTACHMENT BUILDER ---

Future<File?> _saveToTempFile(String path) async {
  try {
    final Directory tempDir = await getTemporaryDirectory();
    final String tempPath = p.join(
      tempDir.path,
      'temp_img_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    final File tempFile = File(tempPath);
    if (path.startsWith('data:image')) {
      final commaIndex = path.indexOf(',');
      if (commaIndex != -1) {
        final base64Str = path.substring(commaIndex + 1);
        final bytes = base64Decode(base64Str.replaceAll(RegExp(r'\s+'), ''));
        await tempFile.writeAsBytes(bytes);
        return tempFile;
      }
    } else if (path.startsWith('http')) {
      final request = await HttpClient().getUrl(Uri.parse(path));
      final response = await request.close();
      final bytes = await consolidateHttpClientResponseBytes(response);
      await tempFile.writeAsBytes(bytes);
      return tempFile;
    }
  } catch (e) {
    debugPrint('Error saving temp file: $e');
  }
  return null;
}

/// Renders a list of attachments (Images/Docs) using a Wrap layout.
Widget _buildAttachmentList({
  Key? key,
  required BuildContext context,
  required List<String> paths,
  required bool isUser,
  required double screenWidth,
}) {
  final bool isTablet = screenWidth >= CortexDesign.medium;

  // Dynamic sizing for items
  final double imageSize = paths.length == 1
      ? (isTablet ? screenWidth * 0.40 : screenWidth * 0.65)
      : (isTablet ? screenWidth * 0.15 : screenWidth * 0.25);
  final double borderRadius = isTablet ? 18.0 : 24.0;
  final int decodeCacheSize =
      (imageSize * MediaQuery.devicePixelRatioOf(context)).toInt();
  return Wrap(
    key: key,
    alignment: isUser ? WrapAlignment.end : WrapAlignment.start,
    runAlignment: WrapAlignment.start,
    spacing: 8.0,
    runSpacing: 8.0,
    children: paths.map((path) {
      final bool isImage = _isImageFile(path);
      final bool isAudio = _isAudioFile(path);
      final bool isVideo = _isVideoFile(path);

      // A. Audio Attachment
      if (isAudio) {
        return AudioPlayerWidget(
          audioPath: path,
          isUser: isUser,
          screenWidth: screenWidth,
        );
      }

      // B. Video Attachment
      if (isVideo) {
        return _VideoAttachmentCard(
          path: path,
          width: imageSize,
          height: imageSize * 0.7,
          borderRadius: borderRadius,
          isTablet: isTablet,
          screenWidth: screenWidth,
        );
      }

      // C. Image Attachment
      if (isImage) {
        final bool isNetworkImage =
            path.startsWith('http://') || path.startsWith('https://');
        final bool isDataImage = path.startsWith('data:image');
        final File file = File(path);
        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(borderRadius),
          clipBehavior:
              Clip.hardEdge, // PERFORMANCE: hardEdge avoids saveLayer
          child: InkWell(
            borderRadius: BorderRadius.circular(borderRadius),
            onTap: () async {
              File? viewFile = file;
              final bool madeCopy = isNetworkImage || isDataImage;
              if (madeCopy) {
                viewFile = await _saveToTempFile(path);
              }
              if (viewFile != null && context.mounted) {
                bool attached = false;
                await Navigator.push(
                  context,
                  PhotoViewer.route(
                    viewFile,
                    onEditImage: (imageFile) {
                      final inputProvider = Provider.of<InputProvider>(
                        context,
                        listen: false,
                      );
                      inputProvider.addAttachment(imageFile, isImage: true);
                      attached = true;
                    },
                  ),
                );
                // Thumbnail cleanup: temp copies created only for viewing
                // are deleted once the viewer closes. Copies handed to the
                // composer (attached) stay — they back the preview & send.
                if (madeCopy && !attached && context.mounted) {
                  try {
                    if (await viewFile.exists()) await viewFile.delete();
                  } catch (e) {
                    debugPrint('[Tiles] temp thumbnail cleanup failed: $e');
                  }
                }
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: Stack(
                children: [
                  isDataImage
                      ? Image.memory(
                          base64Decode(path.split(',').last),
                          width: imageSize,
                          height: imageSize,
                          cacheWidth: decodeCacheSize,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const VertexIcon(
                                size: CortexDesign.icon,
                                Icons.broken_image,
                                color: Colors.grey,
                              ),
                        )
                      : isNetworkImage
                      ? Image.network(
                          path,
                          width: imageSize,
                          height: imageSize,
                          cacheWidth: decodeCacheSize,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const VertexIcon(
                                size: CortexDesign.icon,
                                Icons.broken_image,
                                color: Colors.grey,
                              ),
                        )
                      : Image.file(
                          file,
                          width: imageSize,
                          height: imageSize,
                          cacheWidth: decodeCacheSize,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const VertexIcon(
                                size: CortexDesign.icon,
                                Icons.broken_image,
                                color: Colors.grey,
                              ),
                        ),
                  if (paths.length == 1 && !isUser)
                    Positioned(
                      bottom: 12,
                      left: 12,
                      child: GestureDetector(
                        onTap: () async {
                          // Unified preview: the pill opens the same
                          // PhotoViewer as the tile tap; Edit inside it
                          // hands the image to the composer. No silent
                          // attach, no duplicated UX.
                          File? viewFile = file;
                          if (isNetworkImage || isDataImage) {
                            viewFile = await _saveToTempFile(path);
                          }
                          if (viewFile != null && context.mounted) {
                            bool attached = false;
                            await Navigator.push(
                              context,
                              PhotoViewer.route(
                                viewFile,
                                onEditImage: (imageFile) {
                                  final inputProvider =
                                      Provider.of<InputProvider>(
                                        context,
                                        listen: false,
                                      );
                                  inputProvider.addAttachment(
                                    imageFile,
                                    isImage: true,
                                  );
                                  attached = true;
                                },
                              ),
                            );
                            if ((isNetworkImage || isDataImage) &&
                                !attached &&
                                context.mounted) {
                              try {
                                if (await viewFile.exists()) {
                                  await viewFile.delete();
                                }
                              } catch (e) {
                                debugPrint(
                                  '[Tiles] temp thumbnail cleanup failed: $e',
                                );
                              }
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            AppLocalizations.of(context)!.edit,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (paths.length == 1 && !isUser)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: () async {
                          File? viewFile = file;
                          if (isNetworkImage || isDataImage) {
                            viewFile = await _saveToTempFile(path);
                          }
                          if (viewFile != null && context.mounted) {
                            bool attached = false;
                            await Navigator.push(
                              context,
                              PhotoViewer.route(
                                viewFile,
                                onEditImage: (imageFile) {
                                  // Edit-from-preview: hand the image to
                                  // the composer, mirroring the main tap.
                                  final inputProvider =
                                      Provider.of<InputProvider>(
                                        context,
                                        listen: false,
                                      );
                                  inputProvider.addAttachment(
                                    imageFile,
                                    isImage: true,
                                  );
                                  attached = true;
                                },
                              ),
                            );
                            // Same temp-copy cleanup as the main tap.
                            if ((isNetworkImage || isDataImage) &&
                                !attached &&
                                context.mounted) {
                              try {
                                if (await viewFile.exists()) {
                                  await viewFile.delete();
                                }
                              } catch (e) {
                                debugPrint(
                                  '[Tiles] temp thumbnail cleanup failed: $e',
                                );
                              }
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                          child: const VertexIcon(
                            Icons.ios_share_rounded,
                            color: Colors.white,
                            size: CortexDesign.icon,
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
      // D. Document/File Attachment
      else {
        return GestureDetector(
          onTap: () => _previewDocument(context, path),
          child: Container(
          width: imageSize,
          padding: EdgeInsets.all(screenWidth * 0.03),
          decoration: BoxDecoration(
            color: AppColors.tertiaryColor.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: AppColors.border.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VertexIcon(
                _getFileIcon(path),
                color: AppColors.primaryColor.inverted,
                size: CortexDesign.icon,
              ),
              const SizedBox(height: 6),
              FutureBuilder<String>(
                future: MediaVault.loadLabel(path),
                builder: (_, name) => OverflowText(
                text: name.data ?? MediaVault.label(path),
                maxLines: 2,
                style: TextStyle(
                  color: AppColors.primaryColor.inverted,
                  fontSize: isTablet ? 14.0 : 12,
                  fontWeight: FontWeight.w500,
                ),
              )),
            ],
          ),
        ));
      }
    }).toList(),
  );
}

// --- HELPERS ---

bool _isAudioFile(String path) {
  final normalized = path.split('?').first.toLowerCase();
  if (normalized.startsWith('data:audio')) return true;
  final ext = p.extension(normalized).toLowerCase().replaceAll('.', '');
  return ['mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'].contains(ext);
}

bool _isImageFile(String path) {
  final normalized = path.split('?').first.toLowerCase();
  if (normalized.startsWith('data:image')) return true;
  final ext = p.extension(normalized).toLowerCase().replaceAll('.', '');
  return ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'].contains(ext);
}

bool _isVideoFile(String path) {
  final normalized = path.split('?').first.toLowerCase();
  if (normalized.startsWith('data:video')) return true;
  final ext = p.extension(normalized).toLowerCase().replaceAll('.', '');
  return ['mp4', 'webm', 'mov', 'mkv', 'm4v'].contains(ext);
}

IconData _getFileIcon(String path) {
  final ext = p.extension(path).toLowerCase().replaceAll('.', '');
  switch (ext) {
    case 'pdf':
      return Icons.picture_as_pdf_rounded;
    case 'doc':
    case 'docx':
      return Icons.description_rounded;
    case 'xls':
    case 'xlsx':
    case 'csv':
      return Icons.table_chart_rounded;
    case 'txt':
    case 'md':
      return Icons.text_snippet_rounded;
    case 'json':
    case 'xml':
    case 'html':
    case 'dart':
    case 'js':
    case 'py':
      return Icons.code_rounded;
    default:
      return Icons.insert_drive_file_rounded;
  }
}

Future<void> _previewDocument(BuildContext context, String path) async {
  final unavailable = AppLocalizations.of(context)!.spaceUnavailable;
  final name = await MediaVault.loadLabel(path);
  if (!context.mounted) return;
  final Future<Widget> preview = () async {
    if (kIsWeb || !p.isAbsolute(path)) return Text(unavailable);
    final file = await MediaVault.open(File(path));
    if (!await file.exists()) return Text(unavailable);
    if (p.extension(path).toLowerCase() == '.pdf') return PdfViewer.file(file.path);
    final text = await DocTextExtractor().extractText(file.path).timeout(const Duration(seconds: 15));
    if (text == null || text.trim().isEmpty) return Text(unavailable);
    return SingleChildScrollView(padding: const EdgeInsets.all(18), child: SelectableText(text));
  }();
  await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => Scaffold(
    appBar: AppBar(title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
    body: FutureBuilder<Widget>(
      future: preview,
      builder: (_, snapshot) => snapshot.data ?? Center(child: snapshot.hasError
          ? Text(unavailable) : const CircularProgressIndicator()),
    ),
  )));
}
