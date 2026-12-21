import 'package:cortex/notifications/introvert.dart';
// lib/settings/data_sync/screen.dart
//
// Settings > Data & Sync: cloud sync switches, status, storage usage, export
// and the three scoped delete actions.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app.dart';
import '../../chat/providers/input.dart';
import '../../design.dart';
import '../../internet.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/controller.dart';
import '../../sync/storage_usage.dart';
import '../../theme.dart';
import '../providers/general.dart';
import '../widgets/grouped_button.dart';
import 'downloads.dart';
import 'storage_bar.dart';

class DataSyncScreen extends StatefulWidget {
  const DataSyncScreen({super.key});

  @override
  State<DataSyncScreen> createState() => _DataSyncScreenState();
}

class _DataSyncScreenState extends State<DataSyncScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<SyncController>().refreshUsage());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.watch<SyncController>();
    final width = MediaQuery.sizeOf(context).width;
    final scale = (width / 375).clamp(0.85, 1.25).toDouble();
    final isAnonymous = context.select<SettingsGeneralProvider, bool>(
      (p) => p.isAnonymous,
    );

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
          l10n.dataSyncTitle,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: width * 0.048,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CortexDesign.readingWidth),
          child: RefreshIndicator(
            onRefresh: () => sync.refreshUsage(),
            child: ListView(
              padding: EdgeInsets.fromLTRB(width * 0.04, 8, width * 0.04, 32),
              children: [
                _Description(text: l10n.dataSyncDescription),
                _SectionTitle(l10n.dataSyncSectionSync),
                _syncGroup(context, l10n, sync, scale, isAnonymous),
                const SizedBox(height: 12),
                _StatusCard(scale: scale),
                _SectionTitle(l10n.dataSyncSectionStorage),
                _storageCard(context, l10n, sync, scale),
                _SectionTitle(l10n.dataSyncSectionData),
                _dataGroup(context, l10n, sync, scale),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- sync

  Widget _syncGroup(
    BuildContext context,
    AppLocalizations l10n,
    SyncController sync,
    double scale,
    bool isAnonymous,
  ) {
    final canEnable = sync.isSignedIn && !isAnonymous && !sync.isBusy;
    final on = sync.enabled;
    return SettingsGroupedColumn(
      scale: scale,
      children: [
        _SwitchRow(
          title: l10n.dataSyncCloudSync,
          subtitle: isAnonymous
              ? l10n.dataSyncAnonymousNote
              : l10n.dataSyncCloudSyncSubtitle,
          value: on,
          onChanged: (canEnable || on)
              ? (v) {
                  if (v) {
                    _confirmEnable(context);
                  } else {
                    _confirmDisable(context);
                  }
                }
              : null,
        ),
        _SwitchRow(
          title: l10n.dataSyncWifiOnly,
          value: sync.wifiOnly,
          onChanged: on ? (v) => sync.setWifiOnly(v) : null,
        ),
        _SwitchRow(
          title: l10n.dataSyncChats,
          value: sync.syncChats,
          onChanged: on ? (v) => sync.setSyncChats(v) : null,
        ),
        _SwitchRow(
          title: l10n.dataSyncMedia,
          subtitle: l10n.dataSyncMediaSubtitle,
          value: sync.syncMedia,
          onChanged: on && sync.syncChats ? (v) => sync.setSyncMedia(v) : null,
        ),
      ],
    );
  }

  Future<void> _confirmEnable(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.read<SyncController>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: l10n.dataSyncEnableTitle,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _DialogHeading(l10n.dataSyncEnableStored),
            _DialogText(l10n.dataSyncEnableStoredItems),
            const SizedBox(height: 12),
            _DialogHeading(l10n.dataSyncEnableNotStored),
            _DialogText(l10n.dataSyncEnableNotStoredItems),
            const SizedBox(height: 12),
            _DialogText(l10n.dataSyncEnableProtection, muted: true),
          ],
        ),
        actions: [
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx, false)),
          _DialogAction(l10n.dataSyncEnableConfirm,
              () => Navigator.pop(ctx, true),
              emphasized: true),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    await _guarded(context, () async {
      final unowned = await sync.unownedChatCount();
      if (!context.mounted) return;
      final include =
          unowned == 0 ? false : await _askUnowned(context, unowned);
      if (include == null) return; // cancelled: sync stays off
      await sync.setEnabled(true, includeUnowned: include);
    });
  }

  /// Chats written before the app stored their owner may be someone else's on
  /// a shared device. Returns null when the user backs out.
  Future<bool?> _askUnowned(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: l10n.dataSyncUnownedTitle,
        body: _DialogText(l10n.dataSyncUnownedBody(count)),
        vertical: true,
        actions: [
          _DialogAction(
              l10n.dataSyncUnownedInclude, () => Navigator.pop(ctx, true)),
          _DialogAction(
              l10n.dataSyncUnownedExclude, () => Navigator.pop(ctx, false)),
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  Future<void> _confirmDisable(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.read<SyncController>();
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: l10n.dataSyncDisableTitle,
        body: _DialogText(l10n.dataSyncDisableBody),
        vertical: true,
        actions: [
          _DialogAction(
              l10n.dataSyncDisableKeep, () => Navigator.pop(ctx, 'keep'),
              emphasized: true),
          _DialogAction(
              l10n.dataSyncDisableDelete, () => Navigator.pop(ctx, 'delete'),
              destructive: true),
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx)),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'delete' && !_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    await _guarded(
      context,
      () => sync.setEnabled(false, keepCloudData: choice == 'keep'),
    );
  }

  // ------------------------------------------------------------- storage

  Widget _storageCard(
    BuildContext context,
    AppLocalizations l10n,
    SyncController sync,
    double scale,
  ) {
    final u = sync.localUsage;
    final device = [
      StorageSegment(
          label: l10n.dataSyncCatChats,
          bytes: u[StorageCategory.chats],
          color: StoragePalette.chats),
      StorageSegment(
          label: l10n.dataSyncCatImages,
          bytes: u[StorageCategory.images],
          color: StoragePalette.images),
      StorageSegment(
          label: l10n.dataSyncCatDocuments,
          bytes: u[StorageCategory.documents],
          color: StoragePalette.documents),
      StorageSegment(
          label: l10n.dataSyncCatAudio,
          bytes: u[StorageCategory.audio],
          color: StoragePalette.audio),
      StorageSegment(
          label: l10n.dataSyncCatOtherMedia,
          bytes: u[StorageCategory.otherMedia],
          color: StoragePalette.otherMedia),
      StorageSegment(
          label: l10n.dataSyncCatModels,
          bytes: u[StorageCategory.models],
          color: StoragePalette.models),
      StorageSegment(
          label: l10n.dataSyncCatCache,
          bytes: u[StorageCategory.cache],
          color: StoragePalette.cache),
    ];
    final cloud = sync.cloudUsage;
    final cloudSegments = cloud == null
        ? const <StorageSegment>[]
        : [
            StorageSegment(
                label: l10n.dataSyncCatCloudChats,
                bytes: cloud.docBytes,
                color: StoragePalette.chats),
            StorageSegment(
                label: l10n.dataSyncCatCloudMedia,
                bytes: cloud.mediaBytes,
                color: StoragePalette.images),
          ];
    final cloudTotal = cloudSegments.fold<int>(0, (a, s) => a + s.bytes);

    return Column(
      children: [
        SettingsGroupedColumn(
          scale: scale,
          children: [
            _Padded(
              scale: scale,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _RowLabel(l10n.dataSyncDeviceStorage),
                  const SizedBox(height: 6),
                  StorageBar(
                    segments: device,
                    loading: sync.isLoadingUsage && u.total == 0,
                    totalLabel: l10n.dataSyncTotalUsed(formatBytes(u.total)),
                  ),
                ],
              ),
            ),
            _Padded(
              scale: scale,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _RowLabel(l10n.dataSyncCloudStorage),
                  const SizedBox(height: 6),
                  if (!sync.enabled || cloud == null)
                    _DialogText(l10n.dataSyncCloudStorageOff, muted: true)
                  else
                    StorageBar(
                      segments: cloudSegments,
                      totalLabel:
                          l10n.dataSyncTotalUsed(formatBytes(cloudTotal)),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsGroupedColumn(
          scale: scale,
          children: [
            _NavRow(
              title: l10n.dataSyncClearCache,
              trailing: formatBytes(u[StorageCategory.cache]),
              onTap: () => _guarded(context, () async {
                final drafts = context.read<InputProvider>().attachments;
                final freed = await sync.clearCache(
                  keep: [for (final a in drafts) a.file.path],
                );
                if (context.mounted) {
                  _toast(context, l10n.dataSyncCacheCleared(formatBytes(freed)));
                }
              }),
            ),
            _NavRow(
              title: l10n.dataSyncManageDownloads,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DownloadedFilesScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- data

  Widget _dataGroup(
    BuildContext context,
    AppLocalizations l10n,
    SyncController sync,
    double scale,
  ) {
    return SettingsGroupedColumn(
      scale: scale,
      children: [
        _NavRow(
          title: l10n.dataSyncExport,
          icon: Icons.ios_share,
          onTap: () => _export(context),
        ),
        _NavRow(
          title: l10n.dataSyncDeleteLocal,
          icon: Icons.phone_android,
          onTap: () => _confirmDelete(
            context,
            title: l10n.dataSyncDeleteLocal,
            body: l10n.dataSyncDeleteLocalBody,
            needsNetwork: false,
            action: sync.deleteLocalOnly,
          ),
        ),
        _NavRow(
          title: l10n.dataSyncDeleteCloud,
          icon: Icons.cloud_off,
          enabled: sync.isSignedIn,
          onTap: () => _confirmDelete(
            context,
            title: l10n.dataSyncDeleteCloud,
            body: l10n.dataSyncDeleteCloudBody,
            needsNetwork: true,
            action: sync.deleteCloudOnly,
          ),
        ),
        _NavRow(
          title: l10n.dataSyncDeleteEverywhere,
          icon: Icons.delete_forever,
          destructive: true,
          enabled: sync.isSignedIn,
          onTap: () => _confirmDelete(
            context,
            title: l10n.dataSyncDeleteEverywhere,
            body: l10n.dataSyncDeleteEverywhereBody,
            needsNetwork: true,
            action: sync.deleteEverywhere,
          ),
        ),
      ],
    );
  }

  Future<void> _export(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.read<SyncController>();
    _toast(context, l10n.dataSyncExportPreparing);
    try {
      final path = await sync.exportData();
      await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
    } catch (e) {
      if (context.mounted) _toast(context, l10n.anErrorOccurred);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context, {
    required String title,
    required String body,
    required bool needsNetwork,
    required Future<void> Function() action,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: title,
        body: _DialogText(body),
        actions: [
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx, false)),
          _DialogAction(l10n.delete, () => Navigator.pop(ctx, true),
              destructive: true),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (needsNetwork && !_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    HapticFeedback.mediumImpact();
    await _guarded(context, action);
  }

  // --------------------------------------------------------------- utils

  bool _online(BuildContext context) {
    try {
      return context.read<InternetProvider>().isConnected;
    } catch (_) {
      return true;
    }
  }

  Future<void> _guarded(
    BuildContext context,
    Future<void> Function() op,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await op();
    } catch (e) {
      debugPrint('[DataSync] action failed: $e');
      if (context.mounted) _toast(context, l10n.anErrorOccurred);
    }
  }

  void _toast(BuildContext context, String message) {
    IntrovertNotificationService.show(
      context,
      message,
      type: NotificationType.neutral,
    );
  }
}

// ============================================================== status card

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.watch<SyncController>();
    final width = MediaQuery.sizeOf(context).width;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final (label, color, icon) = switch (sync.phase) {
      SyncPhase.disabled => (
          l10n.dataSyncStateDisabled,
          AppColors.quinaryColor,
          Icons.cloud_off
        ),
      SyncPhase.signedOut => (
          l10n.dataSyncStateSignedOut,
          AppColors.quinaryColor,
          Icons.person_off
        ),
      SyncPhase.syncing => (
          l10n.dataSyncStateSyncing,
          StoragePalette.chats,
          Icons.sync
        ),
      SyncPhase.idle => (
          l10n.dataSyncStateIdle,
          StoragePalette.documents,
          Icons.cloud_done
        ),
      SyncPhase.waitingForWifi => (
          l10n.dataSyncStateWaitingWifi,
          StoragePalette.images,
          Icons.wifi_off
        ),
      SyncPhase.offline => (
          l10n.dataSyncStateOffline,
          StoragePalette.images,
          Icons.cloud_queue
        ),
      SyncPhase.error => (
          l10n.dataSyncStateError,
          StoragePalette.otherMedia,
          Icons.error_outline
        ),
    };
    final last = sync.lastSuccessAt;
    final lastText = last == null
        ? l10n.dataSyncNever
        : DateFormat.yMMMd(locale).add_Hm().format(last);
    final canSync = sync.enabled && sync.syncChats && !sync.isBusy;

    return SettingsGroupedColumn(
      scale: scale,
      children: [
        _Padded(
          scale: scale,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: CortexDesign.iconSize(width)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RowLabel(l10n.dataSyncStatus, muted: true),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: TextStyle(
                            color: AppColors.primaryColor.inverted,
                            fontSize: width * 0.04,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (sync.phase == SyncPhase.syncing)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              if (sync.enabled && sync.pendingChanges > 0) ...[
                const SizedBox(height: 8),
                _DialogText(l10n.dataSyncPending(sync.pendingChanges),
                    muted: true),
              ],
              const SizedBox(height: 8),
              _DialogText('${l10n.dataSyncLastSuccess}: $lastText', muted: true),
            ],
          ),
        ),
        _NavRow(
          title: l10n.dataSyncNow,
          icon: Icons.sync,
          enabled: canSync,
          onTap: () => unawaited(sync.syncNow(manual: true)),
        ),
      ],
    );
  }
}

// ================================================================ widgets

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10, left: 2),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.primaryColor.inverted,
          fontSize: width * 0.05,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Description extends StatelessWidget {
  const _Description({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, top: 4),
        child: _DialogText(text, muted: true),
      );
}

class _RowLabel extends StatelessWidget {
  const _RowLabel(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Text(
      text,
      style: TextStyle(
        color: muted ? AppColors.quinaryColor : AppColors.primaryColor.inverted,
        fontSize: muted ? width * 0.033 : width * 0.041,
        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
      ),
    );
  }
}

class _Padded extends StatelessWidget {
  const _Padded({required this.child, required this.scale});
  final Widget child;
  final double scale;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(
            horizontal: 16 * scale, vertical: 12 * scale),
        child: child,
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final enabled = onChanged != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: 16 * (width / 375).clamp(0.85, 1.25),
              vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RowLabel(title),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      _RowLabel(subtitle!, muted: true),
                    ],
                  ],
                ),
              ),
              Switch.adaptive(
                value: value,
                onChanged: onChanged == null
                    ? null
                    : (v) {
                        HapticFeedback.selectionClick();
                        onChanged!(v);
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.title,
    required this.onTap,
    this.icon,
    this.trailing,
    this.destructive = false,
    this.enabled = true,
  });

  final String title;
  final VoidCallback onTap;
  final IconData? icon;
  final String? trailing;
  final bool destructive;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scale = (width / 375).clamp(0.85, 1.25).toDouble();
    final color =
        destructive ? Colors.red.shade400 : AppColors.primaryColor.inverted;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onTap();
              }
            : null,
        child: Padding(
          padding:
              EdgeInsets.symmetric(horizontal: 16 * scale, vertical: 11 * scale),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: color, size: CortexDesign.iconSize(width)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: width * 0.041,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    trailing!,
                    style: TextStyle(
                        color: AppColors.quinaryColor,
                        fontSize: width * 0.035),
                  ),
                ),
              Icon(Icons.arrow_forward_ios,
                  color: AppColors.quinaryColor,
                  size: CortexDesign.iconSize(width, tier: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CortexDialog extends StatelessWidget {
  const _CortexDialog({
    required this.title,
    required this.body,
    required this.actions,
    this.vertical = false,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Dialog(
      backgroundColor: AppColors.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  width * 0.05, width * 0.05, width * 0.05, width * 0.03),
              child: Text(
                title,
                style: TextStyle(
                  color: AppColors.primaryColor.inverted,
                  fontSize: width * 0.046,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: width * 0.05),
                child: body,
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: AppColors.quinaryColor, thickness: 0.5, height: 1),
            if (vertical)
              ...[
                for (var i = 0; i < actions.length; i++) ...[
                  actions[i],
                  if (i < actions.length - 1)
                    Divider(
                        color: AppColors.quinaryColor,
                        thickness: 0.5,
                        height: 1),
                ],
              ]
            else
              IntrinsicHeight(
                child: Row(
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      Expanded(child: actions[i]),
                      if (i < actions.length - 1)
                        VerticalDivider(
                            width: 1,
                            thickness: 0.5,
                            color: AppColors.quinaryColor),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DialogAction extends StatelessWidget {
  const _DialogAction(
    this.label,
    this.onTap, {
    this.emphasized = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasized;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final color = destructive
        ? Colors.red.shade400
        : emphasized
            ? AppColors.senaryColor
            : AppColors.septenaryColor;
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(vertical: width * 0.04),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: width * 0.04,
            fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _DialogHeading extends StatelessWidget {
  const _DialogHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.primaryColor.inverted,
          fontSize: width * 0.038,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DialogText extends StatelessWidget {
  const _DialogText(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Text(
      text,
      style: TextStyle(
        color: muted ? AppColors.quinaryColor : AppColors.primaryColor.inverted,
        fontSize: width * 0.035,
        height: 1.4,
      ),
    );
  }
}
