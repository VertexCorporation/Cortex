import 'package:cortex/overflow.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/brand/icon.dart';
// lib/settings/data_sync/downloads.dart
//
// Lists downloaded models, documents Cortex created and media downloaded from
// the cloud copy, and lets the user remove them to free space. Removed cloud
// media stays referenced and can be downloaded again.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../chat/providers/session.dart';
import '../../chat/services/offline.dart';
import '../../design.dart';
import '../../l10n/app_localizations.dart';
import '../../library/providers/local.dart';
import '../../sheet.dart';
import '../../sync/controller.dart';
import '../../sync/storage_usage.dart';
import '../../theme.dart';
import '../widgets/panel.dart';
import 'storage_bar.dart';

class DownloadedFilesScreen extends StatefulWidget {
  const DownloadedFilesScreen({super.key});

  @override
  State<DownloadedFilesScreen> createState() => _DownloadedFilesScreenState();
}

class _DownloadedFilesScreenState extends State<DownloadedFilesScreen> {
  List<DownloadedFile>? _files;
  List<DownloadedModel> _models = const [];
  List<DownloadedFile> _documents = const [];
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // One unreadable source must not hide the others.
    Future<List<T>> read<T>(Future<List<T>> Function() source) async {
      try {
        return await source();
      } catch (e) {
        debugPrint('[DataSync] listing failed');
        return [];
      }
    }

    final files = await read(StorageUsageService.downloadedFiles);
    final models = await read(StorageUsageService.downloadedModels);
    final documents = await read(StorageUsageService.generatedDocuments);
    if (!mounted) return;
    setState(() {
      _files = files;
      _models = models;
      _documents = documents;
    });
  }

  Future<void> _delete(List<String> paths) async {
    if (paths.isEmpty) return;
    await _run(() => StorageUsageService.deleteDownloaded(paths));
  }

  Future<void> _deleteModel(DownloadedModel model, String title) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(title, l10n.dataSyncDeleteModelBody)) return;
    await _run(() async {
      if (model.registered) await _uninstall(model.id);
      await StorageUsageService.deleteLocalFile(model.path);
    });
  }

  Future<void> _deleteDocument(DownloadedFile file) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(file.name, l10n.dataSyncDeleteDocumentBody)) return;
    await _run(() => StorageUsageService.deleteLocalFile(file.path));
  }

  Future<void> _uninstall(String id) async {
    final local = context.read<ModelLocalStateProvider>();
    // A loaded model keeps its file open, so the space would not be freed.
    if (context.read<ChatSessionProvider>().modelId == id) {
      await context.read<OfflineService>().releaseModel();
    }
    if (await local.uninstallDownloadedModel(id) == null) {
      throw StateError('Uninstall failed');
    }
  }

  Future<bool> _confirm(String name, String body) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showPreferencePanel<bool>(
      context,
      l10n.dataSyncDeleteFileTitle,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: TextStyle(
              color: AppColors.primaryColor.inverted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(body, style: TextStyle(color: AppColors.quinaryColor)),
          PanelButton(
            l10n.delete,
            () => Navigator.pop(ctx, true),
            danger: true,
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _working = true);
    HapticFeedback.mediumImpact();
    try {
      await action();
    } catch (e) {
      debugPrint('[DataSync] delete failed');
      if (mounted) {
        IntrovertNotificationService.show(
          context,
          AppLocalizations.of(context)!.anErrorOccurred,
          type: NotificationType.error,
        );
      }
    } finally {
      await _load();
      if (mounted) {
        setState(() => _working = false);
        context.read<SyncController>().refreshUsage(includeCloud: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final width = MediaQuery.sizeOf(context).width;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final files = _files;
    final local = context.read<ModelLocalStateProvider>();
    final ready = _models.where((m) => m.registered).toList();
    final unused = _models.where((m) => !m.registered).toList();
    final total = [
      ...?files?.map((f) => f.sizeBytes),
      ..._models.map((m) => m.sizeBytes),
      ..._documents.map((d) => d.sizeBytes),
    ].fold<int>(0, (a, b) => a + b);

    Widget heading(String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.quinaryColor,
                fontSize: width * 0.035,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
    Widget tile({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onDelete,
    }) => ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: EdgeInsets.zero,
      leading: VertexIcon(icon, color: AppColors.primaryColor.inverted),
      title: OverflowText(
        text: title,
        maxLines: 1,
        style: TextStyle(color: AppColors.primaryColor.inverted),
      ),
      subtitle: Text(subtitle, style: TextStyle(color: AppColors.quinaryColor)),
      trailing: IconButton(
        tooltip: l10n.delete,
        icon: VertexIcon(Icons.delete_outline, color: Colors.red.shade400),
        onPressed: _working ? null : onDelete,
      ),
    );
    String details(DownloadedFile f) =>
        '${formatBytes(f.sizeBytes)} · '
        '${DateFormat.yMMMd(locale).format(f.modified)}';
    Widget modelTile(DownloadedModel m) {
      final title = local.titleFor(m.id);
      return tile(
        icon: Icons.memory_outlined,
        title: title,
        subtitle: formatBytes(m.sizeBytes),
        onDelete: () => _deleteModel(m, title),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: VertexIcon(
            Icons.close,
            color: AppColors.primaryColor.inverted,
            size: CortexDesign.iconSize(width, tier: 1),
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          l10n.dataSyncManageDownloads,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: width * 0.046,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: files == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(width * 0.04, 4, width * 0.04, 32),
              children: [
                Text(
                  l10n.dataSyncTotalUsed(formatBytes(total)),
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: width * 0.04,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (files.isEmpty && _models.isEmpty && _documents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        l10n.dataSyncNoDownloads,
                        style: TextStyle(color: AppColors.quinaryColor),
                      ),
                    ),
                  ),
                if (ready.isNotEmpty) heading(l10n.dataSyncCatModels),
                for (final m in ready) modelTile(m),
                if (unused.isNotEmpty) heading(l10n.dataSyncUnusedFiles),
                for (final m in unused) modelTile(m),
                if (_documents.isNotEmpty) heading(l10n.dataSyncCatDocuments),
                for (final d in _documents)
                  tile(
                    icon: _iconFor(d.category),
                    title: d.name,
                    subtitle: details(d),
                    onDelete: () => _deleteDocument(d),
                  ),
                if (files.isNotEmpty)
                  heading(
                    l10n.dataSyncDownloadsDescription,
                    action: TextButton(
                      onPressed: _working
                          ? null
                          : () => _delete(files.map((f) => f.path).toList()),
                      child: Text(
                        l10n.dataSyncDeleteAllDownloads,
                        style: TextStyle(color: Colors.red.shade400),
                      ),
                    ),
                  ),
                for (final f in files)
                  tile(
                    icon: _iconFor(f.category),
                    title: f.name,
                    subtitle: details(f),
                    onDelete: () => _delete([f.path]),
                  ),
              ],
            ),
    );
  }

  IconData _iconFor(StorageCategory c) => switch (c) {
    StorageCategory.images => Icons.image_outlined,
    StorageCategory.audio => Icons.graphic_eq,
    StorageCategory.documents => Icons.description_outlined,
    _ => Icons.insert_drive_file_outlined,
  };
}
