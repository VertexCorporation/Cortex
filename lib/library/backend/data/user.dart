import 'dart:io';
import 'package:mutex/mutex.dart';
// models/backend/data/user.dart

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserModels {
  static final _writes = Mutex();
  static const String _key = 'user_downloaded_models';

  /// Loads a map of `modelId` to `filePath` for downloaded models.
  static Future<Map<String, String>> loadDownloadedModelPaths() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? jsonString = prefs.getString(_key);
      if (jsonString != null) {
        Map<String, dynamic> decodedMap = json.decode(jsonString);
        return decodedMap.map((key, value) => MapEntry(key, value.toString()));
      }
    } catch (e) {
      debugPrint("Error decoding downloaded model paths: $e");
    }
    return {};
  }

  /// Saves the map of downloaded models.
  static Future<void> saveDownloadedModelPaths(
      Map<String, String> models) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, json.encode(models));
    } catch (e) {
      debugPrint("Error encoding downloaded model paths: $e");
    }
  }

  // Preserve the completed byte count, independent of later catalogue revisions.
  static Future<int?> completedBytes(String modelId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('gguf_bytes_$modelId');
  }

  /// Adds or updates a single downloaded model's path.
  static Future<void> addDownloadedModel(
      String modelId, String filePath) async {
    await _writes.protect(() async {
      final models = await loadDownloadedModelPaths();
      final file = File(filePath);
      if (await file.exists()) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('gguf_bytes_$modelId', await file.length());
      }
      models[modelId] = filePath;
      await saveDownloadedModelPaths(models);
    });
  }

  /// Removes a downloaded model entry.
  static Future<void> removeDownloadedModel(String modelId) async {
    await _writes.protect(() async {
      final models = await loadDownloadedModelPaths();
      models.remove(modelId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('gguf_bytes_$modelId');
      await saveDownloadedModelPaths(models);
    });
  }
}
