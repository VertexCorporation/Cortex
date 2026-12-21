import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../chat/providers/input.dart';
import '../../chat/providers/session.dart';
import '../../chat/services/offline.dart';
import '../../glass.dart';
import '../../l10n/app_localizations.dart';
import '../../library/providers/local.dart';
import '../../sheet.dart';
import '../../theme.dart';
import '../services/storage.dart';
import '../widgets/panel.dart';

/// Formats [bytes] with the decimal separator of [locale].
String formatBytes(int bytes, String locale) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit < 2 || value >= 100 ? 0 : 1;
  final number = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: digits,
  ).format(value);
  return '$number ${units[unit]}';
}

/// On-device usage, cache clearing and downloads. Measured once when opened
/// and again after a change; it holds no listeners and makes no requests.
class StorageSection extends StatefulWidget {
  const StorageSection({super.key, this.storage});

  /// Browsers have no app-owned files to measure.
  static bool get supported => !kIsWeb;

  final DeviceStorage? storage;
  @override
  State<StorageSection> createState() => _StorageSectionState();
}

class _StorageSectionState extends State<StorageSection> {
  late final storage = widget.storage ?? DeviceStorage();
  StorageReport? report;
  bool busy = true;
  bool failed = false;
  int? freed;

  /// Attachments waiting in the composer are not part of any message yet.
  List<String> get drafts => [
    for (final a in context.read<InputProvider?>()?.attachments ?? const [])
      a.file.path,
  ];

  @override
  void initState() {
    super.initState();
    measure();
  }

  Future<void> measure() => run(() async {});

  Future<void> clear() => run(() async {
    freed = await storage.clearCache(keep: drafts);
  });

  Future<void> run(Future<void> Function() action) async {
    if (report != null) {
      setState(() {
        busy = true;
        failed = false;
      });
    }
    try {
      await action();
      if (!mounted) return;
      final next = await storage.measure(keep: drafts);
      if (mounted) setState(() => report = next);
    } catch (error) {
      debugPrint('[StorageSection] $error');
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> manage() async {
    final l = AppLocalizations.of(context)!;
    await showPreferencePanel<void>(
      context,
      l.storageDownloads,
      (_) => _Downloads(storage, report!),
    );
    if (mounted) await measure();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final r = report;
    String size(int bytes) => formatBytes(bytes, l.localeName);
    if (r == null) {
      return busy
          ? const SizedBox(height: 96, child: Center(child: SheetBusy(true)))
          : SettingRow(l.anErrorOccurred, measure, value: l.retry);
    }
    final parts = {
      StorageKind.models: l.storageModels,
      StorageKind.files: l.storageFiles,
      StorageKind.chats: l.storageChats,
      StorageKind.cache: l.storageCache,
      StorageKind.other: l.prefOther,
    };
    final cache = r[StorageKind.cache];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            children: [
              _Line(l.storageOnDevice, size(r.total), strong: true),
              for (final part in parts.entries)
                _Line(part.value, size(r[part.key])),
            ],
          ),
        ),
        SettingRow(
          l.storageClear,
          () {
            if (!busy && cache > 0) clear();
          },
          icon: Icons.cleaning_services_outlined,
          value: size(cache),
          trailing: const SizedBox.shrink(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            failed
                ? l.anErrorOccurred
                : freed != null
                ? l.storageFreed(size(freed!))
                : l.storageClearHint,
            style: TextStyle(color: AppColors.quinaryColor, fontSize: 13),
          ),
        ),
        SettingRow(
          l.storageDownloads,
          () {
            if (!busy) manage();
          },
          icon: Icons.download_done_rounded,
          value: size(r.downloads),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.strong = false});
  final String label;
  final String value;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: strong ? CortexGlass.ink : AppColors.quinaryColor,
      fontSize: strong ? 16 : 14,
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _Downloads extends StatefulWidget {
  const _Downloads(this.storage, this.report);
  final DeviceStorage storage;
  final StorageReport report;
  @override
  State<_Downloads> createState() => _DownloadsState();
}

class _DownloadsState extends State<_Downloads> {
  late final models = [...widget.report.models];
  late final documents = [...widget.report.documents];
  bool busy = false;
  bool failed = false;

  Future<void> remove(StoredFile file, String title) async {
    if (busy) return;
    final l = AppLocalizations.of(context)!;
    final confirmed = await showPreferencePanel<bool>(
      context,
      l.storageDeleteTitle,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$title · ${formatBytes(file.bytes, l.localeName)}',
            style: TextStyle(
              color: CortexGlass.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            file is StoredModel
                ? l.storageDeleteModelHint
                : l.storageDeleteDocumentHint,
            style: TextStyle(color: AppColors.quinaryColor),
          ),
          PanelButton(l.delete, () => Navigator.pop(ctx, true), danger: true),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.cancel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (file is StoredModel && file.registered) await uninstall(file.id);
      await widget.storage.delete(file);
      if (mounted) {
        setState(() {
          models.remove(file);
          documents.remove(file);
        });
      }
    } catch (error) {
      debugPrint('[StorageSection] delete: $error');
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> uninstall(String id) async {
    final local = context.read<ModelLocalStateProvider>();
    // A loaded model keeps its file open, so the space would not be freed.
    if (context.read<ChatSessionProvider?>()?.modelId == id) {
      await context.read<OfflineService?>()?.releaseModel();
    }
    if (await local.uninstallDownloadedModel(id) == null) {
      throw StateError('Uninstall failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final local = context.read<ModelLocalStateProvider>();
    Widget row(StoredFile file, String title, IconData icon) => SettingRow(
      title,
      () => remove(file, title),
      icon: icon,
      value: formatBytes(file.bytes, l.localeName),
      trailing: Padding(
        padding: const EdgeInsetsDirectional.only(start: 10),
        child: Icon(
          Icons.delete_outline_rounded,
          size: 20,
          color: AppColors.quinaryColor,
          semanticLabel: l.delete,
        ),
      ),
    );
    final ready = models.where((m) => m.registered);
    final unused = models.where((m) => !m.registered);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetBusy(busy),
        if (failed)
          Text(
            l.anErrorOccurred,
            style: TextStyle(color: AppColors.quinaryColor),
          ),
        if (models.isEmpty && documents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              l.storageNoDownloads,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.quinaryColor),
            ),
          ),
        if (ready.isNotEmpty) ...[
          SettingLabel(l.storageModels),
          SettingGroup([
            for (final m in ready)
              row(m, local.titleFor(m.id), Icons.memory_rounded),
          ]),
        ],
        if (unused.isNotEmpty) ...[
          SettingLabel(l.storageUnused),
          SettingGroup([
            for (final m in unused)
              row(m, local.titleFor(m.id), Icons.memory_rounded),
          ]),
        ],
        if (documents.isNotEmpty) ...[
          SettingLabel(l.storageDocuments),
          SettingGroup([
            for (final d in documents)
              row(d, d.name, Icons.description_outlined),
          ]),
        ],
      ],
    );
  }
}
