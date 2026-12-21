// lib/settings/data_sync/downloads.dart
//
// Lists media downloaded from the cloud copy and lets the user remove it to
// free space. Removed files stay referenced and can be downloaded again.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../design.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/controller.dart';
import '../../sync/storage_usage.dart';
import '../../theme.dart';
import 'storage_bar.dart';

class DownloadedFilesScreen extends StatefulWidget {
  const DownloadedFilesScreen({super.key});

  @override
  State<DownloadedFilesScreen> createState() => _DownloadedFilesScreenState();
}

class _DownloadedFilesScreenState extends State<DownloadedFilesScreen> {
  List<DownloadedFile>? _files;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final files = await StorageUsageService.downloadedFiles();
    if (mounted) setState(() => _files = files);
  }

  Future<void> _delete(List<String> paths) async {
    if (paths.isEmpty) return;
    setState(() => _working = true);
    HapticFeedback.mediumImpact();
    try {
      await StorageUsageService.deleteDownloaded(paths);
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
    final total = files?.fold<int>(0, (a, f) => a + f.sizeBytes) ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: AppColors.primaryColor.inverted,
              size: CortexDesign.iconSize(width, tier: 1)),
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
        actions: [
          if (files != null && files.isNotEmpty)
            TextButton(
              onPressed: _working
                  ? null
                  : () => _delete(files.map((f) => f.path).toList()),
              child: Text(
                l10n.dataSyncDeleteAllDownloads,
                style: TextStyle(color: Colors.red.shade400),
              ),
            ),
        ],
      ),
      body: files == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(width * 0.04, 4, width * 0.04, 32),
              children: [
                Text(
                  l10n.dataSyncDownloadsDescription,
                  style: TextStyle(
                      color: AppColors.quinaryColor, fontSize: width * 0.035),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.dataSyncTotalUsed(formatBytes(total)),
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: width * 0.04,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                if (files.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        l10n.dataSyncNoDownloads,
                        style: TextStyle(color: AppColors.quinaryColor),
                      ),
                    ),
                  ),
                for (final f in files)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(_iconFor(f.category),
                        color: AppColors.primaryColor.inverted),
                    title: Text(
                      f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(color: AppColors.primaryColor.inverted),
                    ),
                    subtitle: Text(
                      '${formatBytes(f.sizeBytes)} · '
                      '${DateFormat.yMMMd(locale).format(f.modified)}',
                      style: TextStyle(color: AppColors.quinaryColor),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.delete_outline,
                          color: Colors.red.shade400),
                      onPressed: _working ? null : () => _delete([f.path]),
                    ),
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
