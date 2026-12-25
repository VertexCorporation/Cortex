// lib/library/backend/data/repository.dart

//
// This file defines the ModelRepository class, which serves as the single source
// of truth for fetching and persisting raw model data. Its sole responsibility
// is to interact with data sources (network, database, shared preferences) and
// manage the raw data lifecycle, including synchronization and caching of raw JSON maps.
//
// This class is part of the data layer and should have no knowledge of business logic
// (like sorting) or UI-facing entities (like ModelEntity).
//

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'defaults.dart';
import 'package:cortex/library/backend/data/crypto.dart';
import 'package:cortex/library/backend/data/database.dart';
import 'package:cortex/library/backend/data/image.dart';
import 'package:cortex/library/backend/data/user.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../crash_report.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:sqflite/sqflite.dart';
import '../security.dart';

part 'repository/sync.dart';
part 'repository/cleanup.dart';
part 'repository/images.dart';
part 'repository/parsing.dart';

/// The [ModelRepository] class is responsible for all low-level data operations
/// related to AI models. It abstracts the data sources from the rest of the application.
class ModelRepository {
  // --- Private Properties ---

  /// In-memory cache for raw model data (`List<Map<String, dynamic>>`) to ensure
  /// fast access after the initial load. This cache is considered the source of truth
  /// for this repository once populated.
  List<Map<String, dynamic>>? _rawModelsCache;

  List<Map<String, dynamic>>? get rawModelsCache => _rawModelsCache;

  // Configuration constants for data synchronization.
  static const Duration _cacheStaleDuration = Duration(hours: 1);
  static const String _prefsKeyLastSync = 'model_data_last_sync_timestamp';
  static const String _prefsKeyLastSyncLang = 'model_data_last_sync_lang';
  static const String _prefsKeyPreservedStaleModelIds =
      'model_data_preserved_stale_model_ids';
  static const String _serverUrl = 'https://cortexishere.com/models';

  // Transient-failure backoff for automatic catalog sync attempts.
  //
  // The catalog GET itself is the only authoritative reachability signal, so
  // when the host is unreachable every warranted sync must actually try the
  // fetch. To keep an empty database (or a stale cache) from hammering the
  // endpoint on every pipeline run, automatic attempts back off
  // exponentially starting at [_syncRetryBackoffBase] and capped at
  // [_syncRetryBackoffCap]. The explicit user Retry action bypasses the
  // backoff entirely (see [forceSyncOnNextLoad]). The state is deliberately
  // session-scoped: a fresh app session always gets one immediate attempt,
  // and any success resets it, so a temporary failure can never permanently
  // prevent future synchronization.
  static const Duration _syncRetryBackoffBase = Duration(seconds: 30);
  static const Duration _syncRetryBackoffCap = Duration(minutes: 10);

  /// Timestamp of the last failed catalog fetch attempt, if any.
  DateTime? _lastSyncFailureAt;

  /// Consecutive failed catalog fetches since the last success.
  int _consecutiveSyncFailures = 0;

  /// Set by the explicit user Retry action so the next initialization pass
  /// bypasses the transient backoff and attempts the real catalog fetch
  /// immediately.
  bool _forceNextSyncAttempt = false;

  /// Singleton instances for database and authentication helpers.
  final Dio _dio;
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'europe-west1');

  /// A completer used as a concurrency lock to prevent multiple simultaneous
  /// synchronization processes from running.
  Completer<void>? _syncCompleter;

  /// Constructor
  ModelRepository({required this._dio});

  // --- Public API ---

  /// Fetches all models, orchestrating caching and network synchronization.
  ///
  /// This is the main entry point for the [ModelService]. It ensures that data
  /// is loaded efficiently, either from the in-memory cache or by triggering a
  /// full initialization and sync process.
  /// Returns a list of raw model data maps, or null on a critical failure.
  Future<List<Map<String, dynamic>>?> getAllModels(
      {required String langCode,
      required Map<String, String> localAssetMap}) async {
    // If a sync process is already running, await its completion to ensure consistency.
    if (_syncCompleter != null) {
      debugPrint(
          "[ModelRepository] A sync process is already running. Awaiting its completion.");
      try {
        await _syncCompleter!.future;
      } catch (_) {
        return _rawModelsCache;
      }
      return _rawModelsCache;
    }

    // If the cache is already populated, return it immediately for performance.
    if (_rawModelsCache != null) {
      return _rawModelsCache;
    }

    // If no sync is running and the cache is empty, start a new initialization process.
    debugPrint("[ModelRepository] Starting new data initialization process.");
    _syncCompleter = Completer<void>();
    try {
      await _initializeAndSync(
          langCode: langCode, localAssetMap: localAssetMap);
      _syncCompleter!.complete();
      return _rawModelsCache;
    } catch (e, s) {
      debugPrint(
          "[ModelRepository] CRITICAL Error during initialization: $e\n$s");
      reportError(
        e,
        s,
        reason: 'ModelRepository initialization failure in _syncCompleter',
      );
      _syncCompleter!.completeError(e);
      return null; // Return null to indicate a failure to the service layer.
    } finally {
      _syncCompleter = null;
    }
  }

  /// Updates the `baseModelId` for a specific model in the database.
  ///
  /// This method handles both encrypted (user-created) and unencrypted (public)
  /// model data by decrypting, updating, and re-encrypting if necessary.
  /// Returns `true` on success, `false` on failure.
  Future<bool> updateBaseModel(String modelId, String newBaseModelId) async {
    const String logPrefix = "[ModelRepository.updateBaseModel]";
    try {
      final db = await _dbHelper.database;
      if (db == null) return false;

      final results =
          await db.query('models', where: 'id = ?', whereArgs: [modelId]);

      if (results.isEmpty) {
        debugPrint(
            "$logPrefix: Model with ID '$modelId' not found in the database.");
        return false;
      }

      final rawJsonString = results.first['raw_json']?.toString() ?? '';
      final isCustomModel =
          modelId.startsWith('self_') || modelId.startsWith('local_');

      Map<String, dynamic> updatedJsonData;
      String? finalJsonToSave;

      if (isCustomModel) {
        final currentUser = _auth.currentUser;
        if (currentUser == null) {
          throw Exception("User not authenticated for encrypted operation.");
        }

        final decryptedJson =
            await CryptoHelper.decrypt(rawJsonString, currentUser.uid);
        if (decryptedJson == null) {
          throw Exception("Failed to decrypt model data for '$modelId'.");
        }

        try {
          updatedJsonData = json.decode(decryptedJson);
        } catch (_) {
          throw Exception("Failed to parse decrypted JSON for '$modelId'.");
        }
        updatedJsonData['baseModelId'] = newBaseModelId;
        finalJsonToSave = await CryptoHelper.encrypt(
          json.encode(updatedJsonData),
          currentUser.uid,
        );
      } else {
        try {
          updatedJsonData = json.decode(rawJsonString);
        } catch (_) {
          throw Exception("Failed to parse raw JSON for '$modelId'.");
        }
        updatedJsonData['baseModelId'] = newBaseModelId;
        finalJsonToSave = json.encode(updatedJsonData);
      }

      await db.update('models', {'raw_json': finalJsonToSave},
          where: 'id = ?', whereArgs: [modelId]);

      // Update the in-memory raw cache to reflect the change immediately.
      if (_rawModelsCache != null) {
        final index = _rawModelsCache!.indexWhere((m) => m['id'] == modelId);
        if (index != -1) {
          _rawModelsCache![index] = updatedJsonData;
          debugPrint(
              "$logPrefix: Hot-patched raw in-memory cache for model '$modelId'.");
        }
      }

      debugPrint(
          "$logPrefix: Successfully updated baseModelId for '$modelId'.");
      return true;
    } catch (e) {
      if (e.toString().contains("SQLITE_FULL")) {
        debugPrint("$logPrefix: DISK FULL. Could not update base model.");
        return false;
      }
      debugPrint("$logPrefix: CRITICAL ERROR updating base model: $e");
      return false;
    }
  }

  /// Clears the in-memory cache of raw models.
  void clearRawCache() {
    _rawModelsCache = null;
    debugPrint("[ModelRepository] In-memory raw model cache cleared.");
  }

  /// Marks the next initialization pass to bypass the transient-failure
  /// backoff. Used by the explicit user Retry action on the library error
  /// screen: a user pressing Retry should always get a real catalog fetch
  /// attempt, regardless of how recently an automatic attempt failed.
  void forceSyncOnNextLoad() {
    _forceNextSyncAttempt = true;
    debugPrint(
        "[ModelRepository] Next sync attempt will bypass the transient backoff (explicit retry).");
  }

  /// Pure decision rule for whether a network sync is warranted.
  ///
  /// Deliberately free of any connectivity-probe input: reachability is
  /// determined by attempting the real catalog fetch — probe results (HEAD
  /// requests or third-party hosts) do not predict whether the GET will
  /// succeed. A sync is warranted when the catalog is absent (empty DB),
  /// stale, or the display language changed; whether the warranted attempt
  /// actually reaches the network is then a matter of the transient backoff
  /// (see [isBackoffElapsed]).
  @visibleForTesting
  static bool isSyncRequired({
    required bool isDbEmpty,
    required bool isCacheStale,
    required bool isLangChanged,
  }) => _syncIsSyncRequired(
    isDbEmpty: isDbEmpty,
    isCacheStale: isCacheStale,
    isLangChanged: isLangChanged,
  );

  /// Exponential backoff applied to automatic catalog fetch attempts after
  /// [consecutiveFailures] consecutive failures. Starts at 30 seconds,
  /// doubles per failure and is capped at 10 minutes, so an unreachable
  /// catalog host is retried at a bounded rate while recovery stays fast.
  /// The explicit user Retry action bypasses this schedule entirely.
  @visibleForTesting
  static Duration syncRetryBackoff({required int consecutiveFailures}) {
    if (consecutiveFailures <= 0) return Duration.zero;
    // base * 2^(n-1): 30s, 1m, 2m, 4m, 8m, then capped at 10m. The shift is
    // clamped so a large failure counter can never overflow.
    final int exp = consecutiveFailures - 1;
    if (exp > 4) return _syncRetryBackoffCap;
    final Duration backoff = _syncRetryBackoffBase * (1 << exp);
    return backoff > _syncRetryBackoffCap ? _syncRetryBackoffCap : backoff;
  }

  /// Pure decision rule for whether the transient backoff still blocks a
  /// new automatic fetch attempt. True (attempt allowed) when no failure is
  /// recorded or the backoff window has fully elapsed.
  @visibleForTesting
  static bool isBackoffElapsed({
    required DateTime? lastFailureAt,
    required int consecutiveFailures,
    required DateTime now,
  }) {
    if (lastFailureAt == null || consecutiveFailures <= 0) return true;
    return now.difference(lastFailureAt) >=
        syncRetryBackoff(consecutiveFailures: consecutiveFailures);
  }

  /// Pure decision rule preventing an empty database result from being
  /// memoized as the session's raw cache. Memoizing `[]` (after a failed or
  /// pathologically empty sync) makes every subsequent [getAllModels] call
  /// return the empty list instantly without any network attempt, leaving
  /// the library dead-ended on the error screen. Only a populated database
  /// may be memoized.
  @visibleForTesting
  static bool shouldMemoizeRawCache({required bool dbHasModels}) => dbHasModels;

  /// Parses the wire catalog into the family containers the UI consumes.
  ///
  /// Composition of [parseServerModelRows] plus the two presentation-only
  /// steps: family grouping and duplicate-ID disambiguation. This is the
  /// wire-contract surface used by tests; persistence stores the rows.
  @visibleForTesting
  static List<Map<String, dynamic>> parseServerModels(
          Map<String, dynamic> rawData, String langCode) =>
      _imagesParseServerModels(rawData, langCode);

  /// Parses the wire catalog into flat records, one per variant entry.
  ///
  /// The wire format nests variant entries under
  /// `producers -> producer -> series -> variant`, and each series carries
  /// shared presentation metadata. A record merges that series-level
  /// metadata (scalars only — sibling variant maps are never duplicated
  /// into records) with one parsed variant entry.
  ///
  /// Records are what gets persisted: each stays a few KB no matter how
  /// many variants a family spans, so a query can never return a row too
  /// big for Android's 2 MB CursorWindow, while read-time normalization
  /// rebuilds exactly the same family containers the UI expects.
  @visibleForTesting
  static List<Map<String, dynamic>> parseServerModelRows(
      Map<String, dynamic> rawData, String langCode) =>
      _parsingParseServerModelRows(rawData, langCode);

  Future<void> _updateLastSyncState(String langCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _prefsKeyLastSync, DateTime.now().toIso8601String());
      await prefs.setString(_prefsKeyLastSyncLang, langCode);
    } catch (e) {
      debugPrint("[ModelRepository] Error saving sync state: $e");
    }
  }
}
