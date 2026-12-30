import 'dart:io';

import 'package:cortex/appbar.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/glass.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/rag/extractors.dart';
import 'package:cortex/security/media_vault.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart' show PdfViewer;

/// The same full-page route for chat attachments and Space documents.
class DocumentViewer extends StatefulWidget {
  const DocumentViewer._(this.path, this.name, this.owner, this.onShare);

  final String path;
  final String name;
  final String owner;
  final VoidCallback? onShare;

  static MaterialPageRoute<void> route(
    String path,
    String name, {
    VoidCallback? onShare,
  }) {
    final owner = MediaVault.owner;
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'DocumentViewer'),
      builder: (_) => DocumentViewer._(path, name, owner, onShare),
    );
  }

  @override
  State<DocumentViewer> createState() => _DocumentViewerState();
}

class _DocumentViewerState extends State<DocumentViewer> {
  bool _saving = false;

  bool get _available => !kIsWeb && p.isAbsolute(widget.path) &&
      !MediaVault.previewsHidden && widget.owner == MediaVault.owner;

  Future<File> _open() async {
    if (!_available) throw StateError('Document unavailable');
    final file = await MediaVault.open(File(widget.path), expected: widget.owner);
    if (!await file.exists() || !_available) throw StateError('Document unavailable');
    return file;
  }

  Future<void> _download() async {
    if (_saving || !_available) return;
    final l = AppLocalizations.of(context)!;
    final generation = MediaVault.visibility.value;
    bool current() => mounted && _available && generation == MediaVault.visibility.value;
    setState(() => _saving = true);
    try {
      final file = await _open();
      final mobile = Platform.isAndroid || Platform.isIOS;
      final bytes = mobile ? await file.readAsBytes() : null;
      if (!current()) return;
      final name = p.basename(widget.name.replaceAll('\\', '/')).trim();
      final target = await FilePicker.saveFile(
        dialogTitle: l.download,
        fileName: name.isEmpty || name == '.' || name == '..' ? p.basename(file.path) : name,
        bytes: bytes,
      );
      if (target == null || !mounted || widget.owner != MediaVault.owner) return;
      if (!mobile && !p.equals(target, file.path)) {
        await file.copy(target);
      }
      if (mounted) {
        IntrovertNotificationService.show(context, l.downloadSuccess,
            type: NotificationType.success);
      }
    } catch (_) {
      if (mounted) {
        IntrovertNotificationService.show(context, l.downloadFailed,
            type: NotificationType.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Widget?> _preview() async {
    final file = await _open();
    final ext = p.extension(file.path).toLowerCase();
    if (ext == '.pdf') return PdfViewer.file(file.path);
    if (widget.onShare != null && ext != '.patch' &&
        (ext.isEmpty || !DocTextExtractor.supportsOnDevice(ext.substring(1)))) {
      return null;
    }
    if (await file.length() > 10 * 1024 * 1024) return null;
    final text = ext == '.patch'
        ? await file.readAsString()
        : await DocTextExtractor().extractText(file.path).timeout(const Duration(seconds: 15));
    if (text == null || text.trim().isEmpty) return null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SelectableText(text),
    );
  }

  // Reopen once after unlock, without resetting PDF zoom on ordinary rebuilds.
  late final ValueNotifier<int> _visibility = MediaVault.visibility;
  Future<Widget?>? _content;

  @override
  void initState() {
    super.initState();
    _visibility.addListener(_reload);
    _content = _available ? _preview() : null;
  }

  void _reload() {
    setState(() => _content = _available ? _preview() : null);
  }

  @override
  void dispose() {
    _visibility.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (!_available) return Scaffold(body: Center(child: Text(l.spaceUnavailable)));
    return Scaffold(
      appBar: CortexAppBar(
        leadingMode: CortexLeadingMode.back,
        titleText: widget.name,
        actionButton: Tooltip(
          message: l.download,
          child: AppBarButton(
            onTap: _download,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : VertexIcon(Icons.download_outlined, size: 22, color: CortexGlass.ink),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<Widget?>(
          key: ValueKey(_visibility.value),
          future: _content,
          builder: (_, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CortexSkeleton(LoadingLayout.files);
            }
            return snapshot.data ?? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.spaceUnavailable),
                  if (widget.onShare != null)
                    TextButton.icon(
                      onPressed: widget.onShare,
                      icon: const VertexIcon(Icons.ios_share),
                      label: Text(l.share),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
