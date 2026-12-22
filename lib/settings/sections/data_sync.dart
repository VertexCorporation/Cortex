import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../sheet.dart';
import '../data_sync/screen.dart';
import '../widgets/panel.dart';

class DataSyncSection extends StatelessWidget {
  const DataSyncSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Widget entry(SyncPanel panel, String title, IconData icon) => SettingRow(
      title,
      () => showPreferencePanel<void>(
        context,
        title,
        (_) => DataSyncPanel(panel),
      ),
      icon: icon,
    );
    return Column(
      children: [
        SettingLabel(l.dataSyncTitle),
        SettingGroup([
          entry(SyncPanel.sync, l.dataSyncCloudSync, Icons.cloud_outlined),
          entry(SyncPanel.status, l.dataSyncStatus, Icons.sync_rounded),
          entry(
            SyncPanel.storage,
            l.dataSyncSectionStorage,
            Icons.storage_rounded,
          ),
          entry(SyncPanel.data, l.dataSyncSectionData, Icons.folder_outlined),
        ]),
      ],
    );
  }
}
