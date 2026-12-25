part of '../download.dart';

extension _FileDownloadHelperTransfers on FileDownloadHelper {
  Future<void> _startDioDownload(String taskId) async {
    final taskInfo = _tasks[taskId];
    if (taskInfo == null) return;

    try {
      String tempFilePath = "${taskInfo.filePath}.tmp";

      if (File(tempFilePath).existsSync()) {
        File(tempFilePath).deleteSync();
      }

      final response = await _dio.get<ResponseBody>(taskInfo.url,
          options: Options(responseType: ResponseType.stream),
          cancelToken: taskInfo.cancelToken);
      final total = int.tryParse(
              response.headers.value(Headers.contentLengthHeader) ?? '') ??
          -1;
      var received = 0;
      final output = await File(tempFilePath).open(mode: FileMode.write);
      try {
        await for (final chunk in response.data!.stream) {
          if (taskInfo.gate != null) await taskInfo.gate!.future;
          if (taskInfo.isCancelledByUser) return;
          await output.writeFrom(chunk);
          received += chunk.length;
          final now = DateTime.now().millisecondsSinceEpoch;
          if (total > 0 && now - (_dioProgressUpdateMs[taskId] ?? 0) >= 250) {
            _dioProgressUpdateMs[taskId] = now;
            taskInfo.onProgress(taskId, 100 * received / total);
          }
        }
      } finally {
        await output.close();
      }
      if (taskInfo.isCancelledByUser) return;
      if (total > 0 && received != total) {
        throw const FormatException('Incomplete download');
      }
      final tempFile = File(tempFilePath);
      if (!await ModelSecurity.isUsableModel(tempFile)) {
        if (await tempFile.exists()) await tempFile.delete();
        throw StateError('Downloaded file is not a valid GGUF model.');
      }

      if (taskInfo.isCancelledByUser) return;
      if (await tempFile.exists()) {
        await tempFile.rename(taskInfo.filePath);
      }

      taskInfo.onProgress(taskId, 100);
      taskInfo.onDownloadCompleted(taskId);
      _tasks.remove(taskId);
      _dioCancelTokens.remove(taskId);
      _dioProgressUpdateMs.remove(taskId);

      debugPrint(
          "[FileDownloadHelper] Dio Download complete for task '$taskId'.");
      DownloadedModelsManager().notifyListenersOfChange();
    } catch (e) {
      if (!identical(_tasks[taskId], taskInfo)) return;
      if (e is DioException && CancelToken.isCancel(e)) {
        debugPrint("[FileDownloadHelper] Dio Download cancelled: $taskId");
      } else {
        debugPrint("[FileDownloadHelper] Dio Download error: $e");
        taskInfo.onDownloadError('Error: $e');
      }
      _tasks.remove(taskId);
      _dioCancelTokens.remove(taskId);
      _dioProgressUpdateMs.remove(taskId);
    }
  }
}
