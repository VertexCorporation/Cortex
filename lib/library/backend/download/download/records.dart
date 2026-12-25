part of '../download.dart';

class DownloadManager extends ChangeNotifier {
  bool isDownloading = false;
  bool isPaused = false;
  bool failed = false;
  bool isDownloaded = false;
  double progress = 0.0; // 0..100
  bool isCancelled = false;
  DateTime lastProgressUpdateTime = DateTime.now();

  void setDownloading(bool val) {
    if (isDownloading == val) return;
    isDownloading = val;
    if (val) failed = false;
    if (val) lastProgressUpdateTime = DateTime.now();
    notifyListeners();
  }

  void setPaused(bool val) {
    if (isPaused == val) return;
    isPaused = val;
    notifyListeners();
  }

  void setDownloaded(bool val) {
    if (isDownloaded == val) return;
    isDownloaded = val;
    notifyListeners();
  }

  void setProgress(double val) {
    if (progress == val) return;
    progress = val;
    lastProgressUpdateTime = DateTime.now();
    notifyListeners();
  }

  void setCancelled(bool val) {
    if (isCancelled == val) return;
    isCancelled = val;
    notifyListeners();
  }
}

class DownloadedModelsManager extends ChangeNotifier {
  static final DownloadedModelsManager _instance =
      DownloadedModelsManager._internal();

  factory DownloadedModelsManager() => _instance;

  DownloadedModelsManager._internal();

  List<DownloadedModel> downloadedModels = [];

  void updateDownloadedModels(List<DownloadedModel> newList) {
    downloadedModels = newList;
    notifyListeners();
  }

  /// Call this whenever a model is downloaded OR uninstalled.
  /// It simply notifies all listeners (like ModelsScreen and ChatScreen)
  /// that they need to reload their data to get the latest download states.
  void notifyListenersOfChange() {
    debugPrint(
        "[DownloadedModelsManager] A downloaded model's state has changed. Notifying all listeners to perform a data refresh.");
    notifyListeners();
  }

  void updateSingleDownloadedModel(String modelTitle, String imagePath) {
    int index =
        downloadedModels.indexWhere((model) => model.name == modelTitle);
    if (index >= 0) {
      downloadedModels[index] =
          DownloadedModel(name: modelTitle, image: imagePath);
    } else {
      downloadedModels.add(DownloadedModel(name: modelTitle, image: imagePath));
    }
    notifyListeners();
  }
}

class DownloadedModel {
  final String name;
  final String image;

  DownloadedModel({required this.name, required this.image});
}
