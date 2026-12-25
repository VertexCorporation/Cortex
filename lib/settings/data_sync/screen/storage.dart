part of '../screen.dart';

extension _DataSyncPanelStateStorage on _DataSyncPanelState {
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
        color: StoragePalette.chats,
      ),
      StorageSegment(
        label: l10n.dataSyncCatImages,
        bytes: u[StorageCategory.images],
        color: StoragePalette.images,
      ),
      StorageSegment(
        label: l10n.dataSyncCatDocuments,
        bytes: u[StorageCategory.documents],
        color: StoragePalette.documents,
      ),
      StorageSegment(
        label: l10n.dataSyncCatAudio,
        bytes: u[StorageCategory.audio],
        color: StoragePalette.audio,
      ),
      StorageSegment(
        label: l10n.dataSyncCatOtherMedia,
        bytes: u[StorageCategory.otherMedia],
        color: StoragePalette.otherMedia,
      ),
      StorageSegment(
        label: l10n.dataSyncCatModels,
        bytes: u[StorageCategory.models],
        color: StoragePalette.models,
      ),
      StorageSegment(
        label: l10n.dataSyncCatCache,
        bytes: u[StorageCategory.cache],
        color: StoragePalette.cache,
      ),
    ];
    final cloud = sync.cloudUsage;
    final cloudSegments = cloud == null
        ? const <StorageSegment>[]
        : [
            StorageSegment(
              label: l10n.dataSyncCatCloudChats,
              bytes: cloud.docBytes,
              color: StoragePalette.chats,
            ),
            StorageSegment(
              label: l10n.dataSyncCatCloudMedia,
              bytes: cloud.mediaBytes,
              color: StoragePalette.images,
            ),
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
                      totalLabel: l10n.dataSyncTotalUsed(
                        formatBytes(cloudTotal),
                      ),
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
                  keep: [for (final draft in drafts) draft.file.path],
                );
                if (context.mounted) {
                  _toast(
                    context,
                    l10n.dataSyncCacheCleared(formatBytes(freed)),
                  );
                }
              }),
            ),
            _NavRow(
              title: l10n.dataSyncManageDownloads,
              onTap: () => showCortexSheet<void>(
                context: context,
                useSafeArea: true,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (ctx) => SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * .78,
                  child: const DownloadedFilesScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
