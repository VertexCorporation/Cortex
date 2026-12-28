import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/brand/icon.dart';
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
import '../services/recent_auth.dart';
import '../services/auth.dart';
import '../widgets/grouped_button.dart';
import 'downloads.dart';
import 'storage_bar.dart';

part 'screen/controls.dart';
part 'screen/storage.dart';

enum SyncPanel { sync, status, storage, data }

class DataSyncPanel extends StatefulWidget {
  const DataSyncPanel(this.panel, {super.key});
  final SyncPanel panel;

  @override
  State<DataSyncPanel> createState() => _DataSyncPanelState();
}

class _DataSyncPanelState extends State<DataSyncPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.panel == SyncPanel.storage) {
        unawaited(context.read<SyncController>().refreshUsage());
      }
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

    return switch (widget.panel) {
      SyncPanel.sync => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetBusy(sync.isBusy),
          if (!SyncController.cloudAvailable)
            _Description(text: l10n.notAvailable),
          _syncGroup(context, l10n, sync, scale, isAnonymous),
        ],
      ),
      SyncPanel.status => _StatusCard(scale: scale),
      SyncPanel.storage => AnimatedSize(
        alignment: Alignment.topCenter,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 270),
        curve: Curves.easeOutCubic,
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          layoutBuilder: (child, old) => Stack(alignment: Alignment.topCenter, children: [
            for (final previous in old) IgnorePointer(child: previous), ?child,
          ]),
          child: KeyedSubtree(
            key: ValueKey((sync.localUsage, sync.cloudUsage)),
            child: _storageCard(context, l10n, sync, scale),
          ),
        ),
      ),
      SyncPanel.data => _dataGroup(context, l10n, sync, scale),
    };
  }

  // ---------------------------------------------------------------- sync

  Widget _syncGroup(
    BuildContext context,
    AppLocalizations l10n,
    SyncController sync,
    double scale,
    bool isAnonymous,
  ) {
    final canEnable =
        SyncController.cloudAvailable &&
        sync.isSignedIn &&
        !isAnonymous &&
        !sync.isBusy;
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
    final account = context.read<AuthService>().currentUser;
    if (account == null || account.isAnonymous) return;
    final ok = await showCortexDialog<bool>(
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
          _DialogAction(
            l10n.dataSyncEnableConfirm,
            () => Navigator.pop(ctx, true),
            emphasized: true,
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    if (context.read<AuthService>().currentUser?.uid != account.uid) return;
    await _guarded(context, () => sync.setEnabled(true));
  }

  Future<void> _confirmDisable(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final sync = context.read<SyncController>();
    final uid = context.read<AuthService>().currentUser?.uid;
    final choice = await showCortexDialog<String>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: l10n.dataSyncDisableTitle,
        body: _DialogText(l10n.dataSyncDisableBody),
        vertical: true,
        actions: [
          _DialogAction(
            l10n.dataSyncDisableKeep,
            () => Navigator.pop(ctx, 'keep'),
            emphasized: true,
          ),
          _DialogAction(
            l10n.dataSyncDisableDelete,
            () => Navigator.pop(ctx, 'delete'),
            destructive: true,
          ),
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx)),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'delete' && !_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    await _guarded(context, () async {
      if (choice == 'delete' && !await RecentAuth.confirm(context, uid)) return;
      if (!context.mounted ||
          uid == null ||
          context.read<AuthService>().currentUser?.uid != uid) {
        return;
      }
      await sync.setEnabled(false, keepCloudData: choice == 'keep');
    });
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
          enabled: SyncController.cloudAvailable && sync.isSignedIn,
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
          enabled: SyncController.cloudAvailable && sync.isSignedIn,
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
    final uid = context.read<AuthService>().currentUser?.uid;
    final ok = await showCortexDialog<bool>(
      context: context,
      builder: (ctx) => _CortexDialog(
        title: title,
        body: _DialogText(body),
        actions: [
          _DialogAction(l10n.cancel, () => Navigator.pop(ctx, false)),
          _DialogAction(
            l10n.delete,
            () => Navigator.pop(ctx, true),
            destructive: true,
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (needsNetwork && !_online(context)) {
      _toast(context, l10n.dataSyncNeedsConnection);
      return;
    }
    HapticFeedback.mediumImpact();
    await _guarded(context, () async {
      if (needsNetwork && !await RecentAuth.confirm(context, uid)) return;
      if (!context.mounted ||
          context.read<AuthService>().currentUser?.uid != uid) {
        return;
      }
      await action();
    });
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
      debugPrint('[DataSync] action failed');
      if (context.mounted) _toast(context, l10n.anErrorOccurred);
    }
  }

  void _toast(BuildContext context, String message) {
    IntrovertNotificationService.show(context, message);
  }
}
