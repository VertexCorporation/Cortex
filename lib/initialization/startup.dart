part of '../initialization.dart';

extension _AppInitializerStartup on AppInitializer {
  /// Checks for app updates using a hybrid approach.
  Future<bool> _checkForAppUpdate() async {
    // --- BYPASS FOR WEB & DEBUG ---
    if (kIsWeb || kDebugMode) return false;

    // --- STRATEGY 1: STORE CHECK (UPGRADER) ---
    try {
      await upgrader.initialize();
      if (upgrader.isUpdateAvailable()) {
        dev.log("[AppInitializer] Upgrader detected a new version.");
        _updateStatus(AppStatus.updateRequired);
        return true;
      }
    } catch (e) {
      dev.log(
        "[AppInitializer] Upgrader check failed: $e. Proceeding to Remote Config fallback.",
      );
    }

    // --- STRATEGY 2: REMOTE CONFIG FALLBACK ---
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;

      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: Duration.zero,
        ),
      );

      await remoteConfig.fetchAndActivate();
      PlanCopy.readActivated();

      final String minRequiredVersion = remoteConfig.getString(
        'min_required_version',
      );

      if (minRequiredVersion.isNotEmpty) {
        final packageInfo = await PackageInfo.fromPlatform();
        final String currentVersion = packageInfo.version;

        dev.log(
          "[AppInitializer] Remote Config Check: Current ($currentVersion) vs Required ($minRequiredVersion)",
        );

        if (_isCurrentVersionLower(currentVersion, minRequiredVersion)) {
          dev.log(
            "[AppInitializer] Remote Config enforcement: Update required.",
          );
          _updateStatus(AppStatus.updateRequired);
          return true;
        }
      }
    } catch (e) {
      dev.log("[AppInitializer] Remote Config check failed: $e");
    }

    return false;
  }

  /// Helper to compare semantic version strings (e.g., "2.9.4" vs "2.9.5").
  /// Returns true if [current] is lower than [required].
  bool _isCurrentVersionLower(String current, String required) {
    try {
      List<int> currParts = current.split('.').map(int.parse).toList();
      List<int> reqParts = required.split('.').map(int.parse).toList();

      // Normalize lengths (e.g. 2.9 vs 2.9.1)
      final length = [
        currParts.length,
        reqParts.length,
      ].reduce((a, b) => a > b ? a : b);
      for (int i = 0; i < length; i++) {
        final int c = i < currParts.length ? currParts[i] : 0;
        final int r = i < reqParts.length ? reqParts[i] : 0;

        if (c < r) return true; // Current is lower
        if (c > r) return false; // Current is higher
      }
    } catch (e) {
      dev.log("[AppInitializer] Error parsing versions: $e");
    }
    return false; // Assume safe if parsing fails
  }

  /// It handles everything that used to block the startup.
  /// This method runs AFTER the main screen is visible.
  Future<void> _performPostStartupTasks() async {
    if (_isPostStartupTasksRunning || _coreServicesReadyCompleter.isCompleted) {
      return;
    }
    _isPostStartupTasksRunning = true;
    try {
      dev.log(
        "[AppInitializer] Phase 2: Starting Background Verification & Heavy Init...",
      );

      // PERF: Kick off Premium Screen preload in parallel with heavy library init.
      // Do NOT await here — let it race against the rest of startup so that by the
      // time the user taps "Use Offer" on the home screen, the cache is likely ready.
      Future<void>? premiumPreloadFuture;
      if (_currentUser != null && _internetProvider.isConnected) {
        dev.log(
          '[AppInitializer] Starting Premium Screen preload (parallel)...',
        );
        premiumPreloadFuture = FundsBackend.preloadInBackground()
            .then((ok) {
              dev.log('[AppInitializer] Premium Screen preload result: $ok');
            })
            .catchError((e) {
              dev.log('[AppInitializer] Premium preload error (non-fatal): $e');
            });
      } else {
        dev.log(
          '[AppInitializer] Skipping Premium preload - user: ${_currentUser != null}, internet: ${_internetProvider.isConnected}',
        );
      }

      // Brief yield to let the UI render smoothly before heavy background work.
      await Future.delayed(const Duration(milliseconds: 300));

      // 1. Initialize Heavy Libraries (Only Timezones & Moderator now)
      await _initializeHeavyLibraries();

      PlanCopy.readActivated();
      if ((kIsWeb || kDebugMode) && _internetProvider.isConnected) {
        unawaited(PlanCopy.refresh());
      }
      // 2. Parallelize Remote Checks (Update & Maintenance)
      if (_internetProvider.isConnected) {
        final results = await Future.wait([
          _checkForAppUpdate(),
          _checkServerStatus(),
        ]);
        if (results[0] || results[1]) {
          dev.log(
            "[AppInitializer] Update or maintenance required. Halting background tasks.",
          );
          return;
        }
      }

      // 3. Verify the User Session
      if (_currentUser != null && _internetProvider.isConnected) {
        await _verifyUserSessionRemote();
      }

      // 4. Background Reconciliations
      _runInBackground(reconcileLocalAndRemoteModelCounts);
      _runInBackground(reconcileAndSyncPurchases);

      if (!kIsWeb && Platform.isAndroid) {
        _runInBackground(ReferralHandler.checkAndStoreReferrer);
      }

      // Wait for premium preload to finish (it likely already has by now).
      if (premiumPreloadFuture != null) {
        await premiumPreloadFuture;
      }

      if (!_coreServicesReadyCompleter.isCompleted) {
        _coreServicesReadyCompleter.complete();
      }
      dev.log("[AppInitializer] Phase 2 Complete. App is fully synced.");
    } finally {
      if (!_coreServicesReadyCompleter.isCompleted) {
        _coreServicesReadyCompleter.complete();
        dev.log("[AppInitializer] Core Services Marked Ready (Finally Block).");
      }
    }
  }

  Future<void> _precacheCoreSvgs() async {
    final List<String> coreSvgs = [
      'assets/cortex.svg',
      'assets/icons/features.svg',
      'assets/icons/on/axon.svg',
      'assets/icons/off/axon.svg',
      'assets/icons/storage.svg',
    ];
    try {
      await Future.wait(
        coreSvgs.map((asset) async {
          final loader = SvgAssetLoader(asset);
          await svg.cache.putIfAbsent(
            loader.cacheKey(null),
            () => loader.loadBytes(null),
          );
        }),
      );
      dev.log("[AppInitializer] Core SVGs precached.");
    } catch (e) {
      dev.log("Error precaching SVGs: $e");
    }
  }

  /// Moved here from main.dart to unblock startup.
  Future<void> _initializeHeavyLibraries() async {
    try {
      // Timezones
      tz.initializeTimeZones();

      // Parallelize Moderator and Notification service initialization
      await Future.wait([
        OfflineModeratorService().initialize(),
        _extrovertNotificationService.initialize(),
        _precacheCoreSvgs(),
      ]);

      _extrovertNotificationService.recordAppOpen();

      dev.log("[AppInitializer] Heavy libraries initialized.");
    } catch (e) {
      dev.log("Error initializing heavy libraries: $e");
    }
  }
}
