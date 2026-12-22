// lib/settings/sections/data_sync.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../l10n/app_localizations.dart';
import '../../routes.dart';
import '../../sync/controller.dart';
import '../../theme.dart';
import '../data_sync/screen.dart';
import '../widgets/grouped_button.dart';

/// Settings entry for "Data & Sync". Shows the current sync state inline and
/// opens [DataSyncScreen].
class DataSyncSection extends StatelessWidget {
  const DataSyncSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final sync = context.watch<SyncController>();
    final state = switch (sync.phase) {
      SyncPhase.syncing => l10n.dataSyncStateSyncing,
      SyncPhase.idle => l10n.dataSyncStateIdle,
      SyncPhase.waitingForWifi => l10n.dataSyncStateWaitingWifi,
      SyncPhase.offline || SyncPhase.error => l10n.dataSyncStateError,
      _ => l10n.dataSyncStateDisabled,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.dataSyncTitle,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: width * 0.05,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: height * 0.01),
        Text(
          l10n.dataSyncDescription,
          style: TextStyle(
            color: AppColors.quinaryColor,
            fontSize: width * 0.035,
          ),
        ),
        SizedBox(height: height * 0.02),
        SettingsGroupedRow(
          position: SettingsRowPosition.standalone,
          scale: (width / 375).clamp(0.85, 1.25),
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).push(
              SlideRightRoute(page: const DataSyncScreen()),
            );
          },
          child: Row(
            children: [
              Icon(
                sync.enabled ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                color: AppColors.primaryColor.inverted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.dataSyncCloudSync,
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: width * 0.041,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                state,
                style: TextStyle(
                  color: AppColors.quinaryColor,
                  fontSize: width * 0.035,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_ios,
                  color: AppColors.primaryColor.inverted, size: 16),
            ],
          ),
        ),
      ],
    );
  }
}
