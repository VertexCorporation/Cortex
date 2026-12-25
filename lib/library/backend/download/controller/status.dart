part of '../controller.dart';

extension _ModelDownloadControllerStatus on ModelDownloadController {
  Future<void> _statusCheckDownloadingStates({
    required List<ModelEntity> models,
    required Map<String, bool> groundTruthDownloadStates,
    bool isFreshStart = false,
  }) async {
    if (kIsWeb) return;

    final tasks = await FlutterDownloader.loadTasks();
    final safeTasks = tasks ?? [];

    final prefs = await SharedPreferences.getInstance();
    bool needsUIRefresh = false;
    final savedPaths = await UserModels.loadDownloadedModelPaths();

    for (final id in _offlineModelAndVariantIds(models)) {
      final manager = managers[id];
      final effectiveManager =
          manager ?? managers.putIfAbsent(id, () => DownloadManager());

      final taskId = prefs.getString('download_task_id_$id');
      final task = taskId == null
          ? null
          : safeTasks.firstWhereOrNull((t) => t.taskId == taskId);

      if (taskId != null && FileDownloadHelper().owns(taskId)) continue;
      bool isTaskRunning = task != null &&
          (task.status == DownloadTaskStatus.running ||
              task.status == DownloadTaskStatus.enqueued ||
              task.status == DownloadTaskStatus.paused);

      if (!isTaskRunning && _activeDownloadCompleters.containsKey(id)) {
        debugPrint(
            "[DownloadController] ZOMBIE LOCK DETECTED for '$id'. Forcing completer termination.");
        final completer = _activeDownloadCompleters[id];
        if (completer != null && !completer.isCompleted) {
          completer.completeError("System process kill detected on resume");
        }
        _activeDownloadCompleters.remove(id);
      }

      if (task == null) {
        if (effectiveManager.isDownloading || effectiveManager.isPaused) {
          debugPrint(
              "[DownloadController] Sync: Task for '$id' disappeared. Resetting UI.");
          effectiveManager
            ..setDownloading(false)
            ..setPaused(false)
            ..setProgress(0);
          needsUIRefresh = true;
        }

        if (taskId != null) {
          await prefs.remove('download_task_id_$id');
          _downloadTaskIds.remove(id);
        }

        // A missing OS task is not evidence that an existing model is
        // disposable. Only remove staging files owned by interrupted transfers.
        if (isFreshStart && taskId != null && !savedPaths.containsKey(id)) {
          final tmp = File('${getFilePathById(id)}.tmp');
          try {
            if (await tmp.exists()) await tmp.delete();
          } on FileSystemException catch (e) {
            debugPrint('Cannot remove interrupted staging file: $e');
          }
          effectiveManager.failed = true;
          needsUIRefresh = true;
        }

        continue;
      }

      _downloadTaskIds[id] = task.taskId;
      effectiveManager.setCancelled(false);

      debugPrint(
          "[DownloadController] Syncing '$id': Status ${task.status}, Progress ${task.progress}");

      switch (task.status) {
        case DownloadTaskStatus.running:
        case DownloadTaskStatus.enqueued:
          effectiveManager
            ..setDownloading(true)
            ..setPaused(false)
            ..setProgress(task.progress.toDouble());
          needsUIRefresh = true;

          // Removed overly aggressive zombie task detection here.
          // It was causing large models on slower networks to be automatically
          // cancelled because they didn't progress by a full 1% within 8 seconds.
          break;

        case DownloadTaskStatus.paused:
          effectiveManager
            ..setDownloading(false)
            ..setPaused(true)
            ..setProgress(task.progress.toDouble());
          needsUIRefresh = true;
          break;

        case DownloadTaskStatus.complete:
          {
            // DURABLE STATE CHECK (bug fix): the passed-in groundTruth map is
            // derived from the CURRENT catalog snapshot. If Synapse renamed or
            // removed the model/variant id — or the reconciliation ran before
            // the file-state scan populated the map — `?? false` wrongly
            // concluded "file missing" and DELETED the persisted UserModels
            // record. That resurrected the reported bug: a downloaded model
            // showing as not-downloaded after app restart. Disk existence and
            // the persisted record are the durable sources of truth; reconcile
            // against them directly and heal inconsistencies.
            final expectedPath = getFilePathById(id);
            final downloadedPaths = await UserModels.loadDownloadedModelPaths();
            final saved = downloadedPaths[id];
            final recordExists = saved != null;
            final validRecord =
                saved != null && await ModelSecurity.isUsableModel(File(saved));
            final fileOnDisk = validRecord ||
                (expectedPath.isNotEmpty &&
                    await ModelSecurity.isUsableModel(File(expectedPath)));
            downloadCompleted[id] = fileOnDisk;
            debugPrint(
                "[DL-SYNC] complete | id='$id' | expectedPath='$expectedPath' | "
                "fileOnDisk=$fileOnDisk | recordExists=$recordExists | "
                "catalogUiState=${groundTruthDownloadStates[id] ?? false}");

            if (fileOnDisk) {
              if (!validRecord) {
                // Heal: the file is durable but the record was lost (e.g. an
                // earlier buggy cleanup, or process death racing the write).
                await UserModels.addDownloadedModel(id, expectedPath);
                debugPrint(
                    "[DL-SYNC] Healed missing UserModels record for '$id'.");
              }
              effectiveManager
                ..setDownloading(false)
                ..setPaused(false)
                ..setDownloaded(true)
                ..setProgress(100);
              await prefs.remove('download_task_id_$id');
              needsUIRefresh = true;
            } else if (recordExists) {
              // File is genuinely gone (externally deleted / OS cleanup) — the
              // record is stale; remove it so the UI truthfully reflects that
              // the model must be re-downloaded.
              debugPrint(
                  "[DL-SYNC] Task complete but file missing on disk. Removing stale record for '$id'.");
              await FlutterDownloader.remove(
                  taskId: task.taskId, shouldDeleteContent: false);
              await prefs.remove('download_task_id_$id');
              await UserModels.removeDownloadedModel(id);
              effectiveManager
                ..setDownloading(false)
                ..setPaused(false)
                ..setDownloaded(false)
                ..setProgress(0);
              needsUIRefresh = true;
            } else {
              debugPrint(
                  "[DL-SYNC] Conflict found for '$id'. Task complete but file missing. Cleaning up.");
              // FIX: Ensure we clean up the zombie task from the downloader DB
              await FlutterDownloader.remove(
                  taskId: task.taskId, shouldDeleteContent: false);
              await prefs.remove('download_task_id_$id');

              // FIX: Ensure we remove the 'downloaded' mark from user models if file is gone
              await UserModels.removeDownloadedModel(id);

              effectiveManager
                ..setDownloading(false)
                ..setDownloaded(false)
                ..setProgress(0);
              needsUIRefresh = true;
            }
            break;
          }

        case DownloadTaskStatus.failed:
          {
            debugPrint(
                "[DownloadController] Sync: Task '$id' failed while backgrounded.");
            effectiveManager
              ..failed = true
              ..setDownloading(false)
              ..setPaused(false)
              ..setProgress(0);

            if (isFreshStart) {
              // DURABLE STATE CHECK (bug fix): only purge the persisted record
              // (and file) when the download has no durable result on disk. A
              // user can hold a successfully downloaded model while a stale
              // failed task lingers in the downloader DB; deleting the record
              // here resurrected the "downloaded model shows as not-downloaded
              // after restart" bug.
              final expectedPath = getFilePathById(id);
              final bool fileOnDisk = expectedPath.isNotEmpty
                  ? await File(expectedPath).exists()
                  : false;
              debugPrint(
                  "[DL-SYNC] failed(isFreshStart) | id='$id' | expectedPath='$expectedPath' | fileOnDisk=$fileOnDisk");
              await FlutterDownloader.remove(
                  taskId: task.taskId, shouldDeleteContent: !fileOnDisk);
              await prefs.remove('download_task_id_$id');
              if (!fileOnDisk) {
                await UserModels.removeDownloadedModel(id);
              }
            } else {
              // Keep for resume if simple lifecycle resume
              needsUIRefresh = true;
            }
            break;
          }

        case DownloadTaskStatus.canceled:
          {
            effectiveManager
              ..setDownloading(false)
              ..setPaused(false)
              ..setProgress(0);

            if (isFreshStart) {
              // DURABLE STATE CHECK (bug fix): see the failed-case comment —
              // never delete a working download's record because a stale
              // canceled task lingers in the downloader DB.
              final expectedPath = getFilePathById(id);
              final bool fileOnDisk = expectedPath.isNotEmpty
                  ? await File(expectedPath).exists()
                  : false;
              debugPrint(
                  "[DL-SYNC] canceled(isFreshStart) | id='$id' | expectedPath='$expectedPath' | fileOnDisk=$fileOnDisk");
              await FlutterDownloader.remove(
                  taskId: task.taskId, shouldDeleteContent: !fileOnDisk);
              await prefs.remove('download_task_id_$id');
              if (!fileOnDisk) {
                await UserModels.removeDownloadedModel(id);
              }
            } else {
              await prefs.remove('download_task_id_$id');
            }
            needsUIRefresh = true;
            break;
          }

        default: // undefined
          break;
      }
    }

    if (needsUIRefresh) {
      onStateChange();
    }
  }

  //================================================================================
  // Private Helpers
  //================================================================================

  Iterable<String> _offlineModelAndVariantIds(List<ModelEntity> models) sync* {
    for (final model in models) {
      if (model.isServerSide) continue;

      yield model.id;

      final variants = model.variants;
      if (variants == null || variants.isEmpty) continue;

      for (final variantId in variants.keys) {
        yield variantId;
      }
    }
  }
}
