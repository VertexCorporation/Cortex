part of '../repository.dart';

// --- STATIC PARSING HELPERS (ISOLATE-READY) ---

/// Static entry point for the isolate to parse server data.
///
/// Returns the flat per-variant records that are persisted. Family
/// presentation containers are rebuilt at read time by
/// [ModelDefaults.normalizeModelFamilies]; persisting the containers
/// themselves produced rows far larger than Android's 2 MB CursorWindow.
List<Map<String, dynamic>> _parseServerDataIsolate(
    Map<String, dynamic> params) {
  final rawData = params['data'] as Map<String, dynamic>;
  final langCode = params['langCode'] as String;
  return ModelRepository.parseServerModelRows(rawData, langCode);
}

List<Map<String, dynamic>> _imagesParseServerModels(
        Map<String, dynamic> rawData, String langCode) =>
    ModelSecurity.disambiguateDuplicateModelIds(
      ModelDefaults.normalizeModelFamilies(
        ModelRepository.parseServerModelRows(rawData, langCode),
      ),
    );

extension _ModelRepositoryImages on ModelRepository {
  /// Downloads and caches model images from Firebase Storage.
  Future<void> _syncModelImages(List<Map<String, dynamic>> allModels,
      Map<String, String> localAssetMap) async {
    // Web: there is no local file system for the image cache; model images
    // fall back to their asset/network sources there.
    if (kIsWeb) return;
    final docsDir = await getApplicationDocumentsDirectory();
    final imageCacheDir = Directory(p.join(docsDir.path, 'model_images'));
    if (!await imageCacheDir.exists()) {
      await imageCacheDir.create(recursive: true);
    }

    final cachedImagePaths = await ModelImageCache.loadPaths();

    for (final modelData in allModels) {
      final modelId = modelData['id'] as String;
      final serverImagePath = modelData['imagePath'] as String?;
      final producer = modelData['producer'] as String? ?? '';
      final isCustomModel =
          modelId.startsWith('self_') || modelId.startsWith('local_');

      if (isCustomModel ||
          serverImagePath == null ||
          serverImagePath.startsWith('assets/')) {
        continue;
      }

      bool hasLocalAsset = false;
      final modelIdLower = modelId.toLowerCase();

      if (localAssetMap.containsKey(modelIdLower)) {
        hasLocalAsset = true;
      } else if (_findBestAssetMatch(modelId, localAssetMap) != null) {
        hasLocalAsset = true;
      } else if (_findBestAssetMatch(producer, localAssetMap) != null) {
        hasLocalAsset = true;
      }

      final bool needsDownload =
          !cachedImagePaths.containsKey(modelId) && !hasLocalAsset;

      if (needsDownload) {
        try {
          debugPrint(
              "[ModelRepository] Attempting to download image for '$modelId' from path: '$serverImagePath'");
          final result = await _functions
              .httpsCallable('getCoverDownloadUrl')
              .call({'filePath': serverImagePath});

          final signedUrl = result.data?['signedUrl'] as String?;
          if (signedUrl == null || signedUrl.isEmpty) {
            throw Exception(
                'Cloud Function returned null or empty signedUrl for $serverImagePath');
          }

          final response = await _dio.get<List<int>>(
            signedUrl,
            options: Options(responseType: ResponseType.bytes),
          );

          if (response.statusCode == 200 && response.data != null) {
            final fileName = p.basename(serverImagePath);
            final localFile = File(p.join(imageCacheDir.path, fileName));
            await localFile.writeAsBytes(response.data!);
            await ModelImageCache.add(modelId, localFile.path);
            debugPrint(
                "[ModelRepository] Successfully downloaded and cached image for '$modelId'.");
          } else {
            throw DioException(
              requestOptions: response.requestOptions,
              response: response,
              error:
                  'Failed image download for $signedUrl with status: ${response.statusCode}',
            );
          }
        } on FirebaseFunctionsException catch (e, s) {
          if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
            debugPrint(
                "[ModelRepository] A predictable network error ('${e.code}') occurred during image sync for '$modelId'. This is not a bug. Error: ${e.message}");
          } else {
            debugPrint(
                "[ModelRepository] An unexpected FirebaseFunctionsException occurred for '$modelId': ${e.code} - ${e.message}");
            reportError(e, s,
                reason:
                    'Unexpected Firebase Functions error in image sync for $modelId');
          }
        } on DioException catch (e, s) {
          if (e.type == DioExceptionType.connectionError ||
              e.error is SocketException) {
            debugPrint(
                "[ModelRepository] A predictable network error occurred during image download for '$modelId'. This is not a bug. Error: $e");
          } else {
            debugPrint(
                "[ModelRepository] CRITICAL: Dio download failed for model '$modelId' image. Error: $e");
            reportError(e, s,
                reason: 'Failed to download model image for $modelId with Dio');
          }
        } catch (e, s) {
          debugPrint(
              "[ModelRepository] An unexpected generic error occurred during image sync for '$modelId': $e");
          reportError(e, s,
              reason: 'Unexpected generic failure in image sync for $modelId');
        }
      }
    }
  }

  // --- PERSISTENCE HELPERS ---

  /// Finds the best possible asset path by checking if a model identifier contains
  /// any of the keys from the asset map. It prioritizes longer matches.
  String? _findBestAssetMatch(
      String modelIdentifier, Map<String, String> localAssetMap) {
    String? bestMatchKey;
    final identifier = modelIdentifier.toLowerCase();

    // Loop through all keys in our asset map.
    for (final assetKey in localAssetMap.keys) {
      // If the model's ID contains one of the map keys...
      if (identifier.contains(assetKey)) {
        // ...and if this is the first match we've found, or if this key is longer
        // (more specific) than the previous best match...
        if (bestMatchKey == null || assetKey.length > bestMatchKey.length) {
          // ...then save this as our new best match.
          bestMatchKey = assetKey;
        }
      }
    }
    // If we found a best match, return its corresponding path from the map.
    return bestMatchKey != null ? localAssetMap[bestMatchKey] : null;
  }
}
