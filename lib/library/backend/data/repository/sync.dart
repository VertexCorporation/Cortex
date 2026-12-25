part of '../repository.dart';

bool _syncIsSyncRequired({
  required bool isDbEmpty,
  required bool isCacheStale,
  required bool isLangChanged,
}) =>
    isDbEmpty || isCacheStale || isLangChanged;

extension _ModelRepositorySync on ModelRepository {
  // --- Private Core Logic ---

  /// Orchestrates the entire data initialization and synchronization pipeline.
  Future<void> _initializeAndSync(
      {required String langCode,
      required Map<String, String> localAssetMap}) async {
    final prefs = await SharedPreferences.getInstance();
    await _cleanupPreservedStaleModelsThatAreNoLongerDownloaded(prefs);

    final lastSyncTimeString = prefs.getString(ModelRepository._prefsKeyLastSync);
    final lastSyncTime = lastSyncTimeString != null
        ? DateTime.tryParse(lastSyncTimeString)
        : null;
    final lastSyncLangCode = prefs.getString(ModelRepository._prefsKeyLastSyncLang);

    final initialDbMaps =
        await _dbHelper.getAllModels(userId: _auth.currentUser?.uid);

    final isDbEmpty = !initialDbMaps.any((row) {
      final id = row['id']?.toString() ?? '';
      return id.isNotEmpty &&
          !id.startsWith('self_') &&
          !id.startsWith('local_');
    });
    final isCacheStale = lastSyncTime == null ||
        DateTime.now().difference(lastSyncTime) > ModelRepository._cacheStaleDuration;
    final isLangChanged =
        lastSyncLangCode != null && lastSyncLangCode != langCode;

    // The catalog GET itself is the only authoritative reachability signal.
    // HEAD probes and generic third-party host checks (one.one.one.one,
    // icanhazip.com...) can both succeed while the real fetch fails — WAFs,
    // proxies and carrier networks frequently treat HEAD and GET
    // differently — and a passing probe proves nothing about the subsequent
    // fetch. So when a sync is warranted we simply attempt the real fetch
    // directly and classify its actual failure (DNS, timeout, TLS, HTTP
    // status, parsing). A transient backoff keeps an unreachable endpoint
    // from being hammered by repeated pipeline runs; the explicit user Retry
    // action bypasses it (see [forceSyncOnNextLoad]).
    final syncRequired = _forceNextSyncAttempt ||
        ModelRepository.isSyncRequired(
          isDbEmpty: isDbEmpty,
          isCacheStale: isCacheStale,
          isLangChanged: isLangChanged,
        );

    final bool forced = _forceNextSyncAttempt;
    _forceNextSyncAttempt = false;

    bool syncSucceeded = false;
    bool attemptedSync = false;
    if (syncRequired) {
      final bool backoffElapsed = ModelRepository.isBackoffElapsed(
        lastFailureAt: _lastSyncFailureAt,
        consecutiveFailures: _consecutiveSyncFailures,
        now: DateTime.now(),
      );

      if (forced || backoffElapsed) {
        if (forced) {
          debugPrint(
              "[ModelRepository] Explicit retry: bypassing transient backoff after $_consecutiveSyncFailures consecutive failure(s).");
        }
        attemptedSync = true;
        debugPrint(
            "[ModelRepository] Sync required (DB empty: $isDbEmpty, stale: $isCacheStale, lang changed: $isLangChanged). Attempting the real catalog fetch.");
        syncSucceeded = await _syncWithServer(langCode, isCritical: isDbEmpty);

        if (syncSucceeded) {
          _lastSyncFailureAt = null;
          _consecutiveSyncFailures = 0;
        } else {
          _lastSyncFailureAt = DateTime.now();
          _consecutiveSyncFailures++;
          final backoff =
              ModelRepository.syncRetryBackoff(consecutiveFailures: _consecutiveSyncFailures);
          debugPrint(
              "[ModelRepository] Catalog fetch failed ($_consecutiveSyncFailures consecutive failure(s)). Backing off for $backoff before the next automatic attempt.");
        }
      } else {
        debugPrint(
            "[ModelRepository] Sync required, but the catalog host failed recently ($_consecutiveSyncFailures consecutive failure(s)) and the transient backoff has not elapsed. Serving local data; the next automatic attempt retries after the backoff window.");
      }
    } else {
      debugPrint("[ModelRepository] Sync not required. Loading from local DB.");
    }

    final mapsFromDb =
        await _dbHelper.getAllModels(userId: _auth.currentUser?.uid);

    // A failed sync with an empty database must NOT be memoized as an empty
    // raw cache: `[]` would make every subsequent [getAllModels] call return
    // the empty list instantly without any network attempt, leaving the
    // library stuck on the error screen until a call path that happens to
    // clear the cache runs. Keeping the cache unset lets the next call
    // (retry button, tab revisit, language change, chat flow) re-run the
    // pipeline and recover as soon as the catalog is reachable.
    if (ModelRepository.shouldMemoizeRawCache(dbHasModels: mapsFromDb.isNotEmpty)) {
      _rawModelsCache = mapsFromDb;
      debugPrint(
          "[ModelRepository] Raw cache initialized with ${_rawModelsCache?.length ?? 0} models from database.");
    } else {
      _rawModelsCache = null;
      debugPrint(
          "[ModelRepository] Database is empty (sync completed: $syncSucceeded). Raw cache left unset so the next attempt can retry.");
    }

    // Image sync only does meaningful network work when it is likely to
    // succeed: right after a successful catalog fetch (network proven) or
    // when no fetch was attempted at all (fresh local data; missing images
    // are rare and each download is individually guarded). Directly after a
    // failed fetch the network is probably unavailable, so the extra image
    // requests are skipped instead of stalling the pipeline.
    if (_rawModelsCache != null && (syncSucceeded || !attemptedSync)) {
      await _syncModelImages(_rawModelsCache!, localAssetMap);

      // After image sync is complete, invalidate the in-memory cache of image paths.
      // This forces the ModelService to re-load the fresh data from persistent storage
      // instead of using a stale in-memory version.
      ModelImageCache.invalidateInMemoryCache();
      debugPrint(
          "[ModelRepository] Invalidated image path cache to force a fresh read.");
    }
  }

  /// Manages the full server synchronization flow.
  ///
  /// Returns true only when the catalog was fetched, validated and stored
  /// completely. Returns false when the fetch was rejected or failed, letting
  /// the caller decide how to treat a possibly-empty database. Never throws:
  /// an orchestration failure must not turn a usable local catalog into a
  /// dead-end error screen.
  Future<bool> _syncWithServer(String langCode,
      {required bool isCritical}) async {
    debugPrint("[ModelRepository] Starting full model sync with server...");
    try {
      final validPublicIds =
          await _fetchAndStorePublicModels(langCode, isCritical: isCritical);
      if (validPublicIds == null) {
        debugPrint(
            "[ModelRepository] Server sync was rejected or incomplete. Preserving local catalog and last-sync state.");
        return false;
      }

      debugPrint(
          "[ModelRepository] Public model sync complete. Found ${validPublicIds.length} valid IDs.");

      await _cleanupStaleModels(validPublicIds);

      await _updateLastSyncState(langCode);
      debugPrint("[ModelRepository] Sync process fully complete.");
      return true;
    } catch (e, s) {
      debugPrint(
          "[ModelRepository] CRITICAL ERROR during sync orchestration: $e\n$s");
      reportError(e, s, reason: 'ModelRepository sync orchestration failure');
      return false;
    }
  }

  /// Central diagnostics for catalog sync failures.
  ///
  /// Every failure mode leaves a Crashlytics breadcrumb, and when the failure
  /// is critical (the local database is empty, so the user is stuck on the
  /// "could not load" screen) a non-fatal error is recorded with a precise,
  /// machine-readable mode. This makes device/network-specific catalog
  /// failures (carrier filtering, DNS quirks, TLS interception, WAF
  /// challenges, captive portals...) visible in production instead of only
  /// in debugPrint.
  void _reportSyncFailure(String mode,
      {Object? error,
      StackTrace? stack,
      required bool critical,
      bool alwaysRecord = false}) {
    final description = error == null ? mode : '$mode ($error)';
    debugPrint("[ModelRepository] Model sync failure: $description");
    reportLog('ModelCatalogSync failed: $description');
    if (critical || alwaysRecord) {
      reportError(
        error ?? Exception('ModelCatalogSyncFailed:$mode'),
        stack ?? StackTrace.current,
        reason: 'ModelCatalogSyncFailed:$mode',
      );
    }
  }

  /// Fetches the public model list from the remote server.
  ///
  /// Returns null when the remote response cannot be trusted as a complete,
  /// successful catalog. Null prevents stale cleanup and prevents the client from
  /// advancing its last-successful-sync timestamp.
  ///
  /// [isCritical] marks that the local database is empty, meaning the caller
  /// has nothing to fall back on and the user would see the library error
  /// screen; such failures are reported to Crashlytics with their exact mode.
  Future<Set<String>?> _fetchAndStorePublicModels(String langCode,
      {required bool isCritical}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        ModelRepository._serverUrl,
        options: Options(
          validateStatus: (status) {
            return status != null && status < 500;
          },
        ),
      );

      if (response.statusCode != 200) {
        debugPrint(
            "[ModelRepository] Server returned status ${response.statusCode}. Skipping sync.");
        _reportSyncFailure('http_${response.statusCode}', critical: isCritical);
        return null;
      }

      if (response.data == null) {
        debugPrint("[ModelRepository] Server returned empty data.");
        _reportSyncFailure('empty_body', critical: isCritical);
        return null;
      }

      final rawServerData = response.data!;

      debugPrint(
          "[ModelRepository] Parsing server data into per-variant rows in background isolate...");
      final parsedServerRows = await compute(
        _parseServerDataIsolate,
        {'data': rawServerData, 'langCode': langCode},
      );

      if (parsedServerRows.isEmpty) {
        debugPrint(
            "[ModelRepository] Parsed catalog is empty. Treating response as incomplete.");
        _reportSyncFailure('empty_catalog', critical: isCritical);
        return null;
      }

      final parsedFallbackRows = await compute(
        _parseServerDataIsolate,
        {
          'data': {'producers': rawServerData['fallback'] ?? {}},
          'langCode': langCode
        },
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fallback', json.encode(parsedFallbackRows));

      // Filter out local/custom IDs and malformed entries. A remote catalog must
      // never impersonate user-created/local model namespaces.
      final modelsToInsert = parsedServerRows.where((modelData) {
        final id = modelData['id']?.toString().trim() ?? '';
        return id.isNotEmpty &&
            !id.startsWith('self_') &&
            !id.startsWith('local_');
      }).toList();

      if (modelsToInsert.isEmpty) {
        debugPrint(
            "[ModelRepository] No valid public models remained after validation.");
        _reportSyncFailure('no_valid_public_models', critical: isCritical);
        return null;
      }

      final currentModels =
          await _dbHelper.getAllModels(userId: _auth.currentUser?.uid);
      final existingPublicCount = currentModels.where((model) {
        final id = model['id']?.toString() ?? '';
        return id.isNotEmpty &&
            !id.startsWith('self_') &&
            !id.startsWith('local_');
      }).length;

      if (!ModelSecurity.isPlausibleCatalogReplacement(
        existingCount: existingPublicCount,
        incomingCount: modelsToInsert.length,
      )) {
        debugPrint(
            "[ModelRepository] Catalog shrink guard rejected ${modelsToInsert.length} incoming models against $existingPublicCount existing public models.");
        _reportSyncFailure('catalog_shrink_guard', critical: isCritical);
        return null;
      }

      final validServerIds = modelsToInsert
          .map((model) => model['id']?.toString().trim() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      var writeFailed = false;
      final db = await _dbHelper.database;
      if (db != null) {
        const int batchSize = 50; // Optimal chunk size to prevent locking

        for (var i = 0; i < modelsToInsert.length; i += batchSize) {
          final end = (i + batchSize < modelsToInsert.length)
              ? i + batchSize
              : modelsToInsert.length;
          final currentBatch = modelsToInsert.sublist(i, end);

          final batch = db.batch();

          for (var modelData in currentBatch) {
            batch.insert(
                'models',
                {
                  'id': modelData['id'],
                  'producer': modelData['producer'] ?? 'Unknown',
                  'title': modelData['title'] ?? modelData['id'],
                  'is_server_side': (modelData['type'] != 'offline') ? 1 : 0,
                  'type': modelData['type'] ?? 'online',
                  'raw_json': json.encode(modelData),
                },
                conflictAlgorithm: ConflictAlgorithm.replace);
          }

          try {
            await batch.commit(noResult: true);
            await Future.delayed(Duration.zero);
          } catch (e) {
            if (e.toString().contains("SQLITE_FULL")) {
              debugPrint(
                  "[ModelRepository] DISK FULL. Aborting model sync save without advancing sync state.");
              writeFailed = true;
              break;
            } else {
              rethrow;
            }
          }
        }
      }

      if (writeFailed) {
        _reportSyncFailure('disk_full', critical: isCritical);
        return null;
      }

      await Future.delayed(const Duration(milliseconds: 100));
      await _dbHelper.optimizeDatabase();

      return validServerIds;
    } on DioException catch (e, s) {
      // Server-side failures (5xx). validateStatus lets these throw while
      // non-5xx responses pass through to the status check above, so every
      // rejected-by-server outcome lands here or in the 200-only check.
      final status = e.response?.statusCode;
      if (status != null && status >= 500) {
        if (status == 500) {
          debugPrint(
              "[ModelRepository] Server Error (500). Using local cache instead.");
          _reportSyncFailure('server_500', error: e, critical: isCritical);
        } else {
          debugPrint(
              "[ModelRepository] Server Error ($status). Using local cache instead.");
          _reportSyncFailure('http_$status', error: e, critical: isCritical);
        }
        return null;
      }

      final errorString = e.toString();
      if (errorString.contains("CERTIFICATE_VERIFY_FAILED") ||
          errorString.contains("HandshakeException")) {
        debugPrint(
            "[ModelRepository] SSL/Certificate Error detected (Likely user network issue). Using local cache.");
        _reportSyncFailure('tls_certificate',
            error: e.error ?? e.message, stack: s, critical: isCritical);
        return null;
      }

      // Fine-grained network classification so production Crashlytics
      // records pinpoint the exact layer that failed on device-specific
      // networks: timeouts, DNS resolution, low-level socket errors, and
      // generic connection failures.
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        debugPrint(
            "[ModelRepository] Network timeout (${e.type}). Using local cache.");
        _reportSyncFailure('network_timeout',
            error: e.error ?? e.message, stack: s, critical: isCritical);
        return null;
      }

      if (e.error is SocketException) {
        final socketMessage = (e.error as SocketException).toString();
        if (socketMessage.contains('Failed host lookup')) {
          debugPrint(
              "[ModelRepository] DNS lookup for the catalog host failed. Using local cache.");
          _reportSyncFailure('dns_lookup_failed',
              error: e.error, stack: s, critical: isCritical);
        } else {
          debugPrint(
              "[ModelRepository] Socket error during catalog fetch. Using local cache.");
          _reportSyncFailure('network_socket_error',
              error: e.error, stack: s, critical: isCritical);
        }
        return null;
      }

      if (e.type == DioExceptionType.connectionError) {
        debugPrint(
            "[ModelRepository] Connection error during catalog fetch. Using local cache.");
        _reportSyncFailure('network_connection_error',
            error: e.error ?? e.message, stack: s, critical: isCritical);
        return null;
      }

      debugPrint("[ModelRepository] Unexpected DioException: $e");
      _reportSyncFailure('unexpected_dio_${e.type.name}',
          error: e, stack: s, critical: isCritical, alwaysRecord: true);
      return null;
    } catch (e, s) {
      debugPrint("[ModelRepository] Generic error: $e");
      // Captures malformed responses (e.g. a captive portal answering with
      // an HTML page), type errors and any other non-network failure.
      _reportSyncFailure('parse_or_unexpected',
          error: e, stack: s, critical: isCritical, alwaysRecord: true);
      return null;
    }
  }
}
