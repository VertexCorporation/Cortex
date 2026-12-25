part of '../offline.dart';

extension _OfflineServiceLoading on OfflineService {
  // ===========================================================================
  // Public API
  // ===========================================================================

  /// Queries available RAM and caps context when memory is under pressure.
  /// KV-cache allocation grows with context size, so device tier alone is not
  /// enough when other apps or the loaded model are using memory.
  Future<int> _computeOptimalContextSize() async {
    try {
      const memoryChannel = MethodChannel('com.vertex.cortex/memory');

      // Get total and used RAM
      int totalRAM =
          await memoryChannel.invokeMethod<int>('getDeviceMemory') ?? 4096;
      int usedRAM =
          await memoryChannel.invokeMethod<int>('getUsedMemory') ?? 2048;

      // Calculate free RAM
      int freeRAM = totalRAM - usedRAM;

      // iOS: the OS and other apps already claim a large share of physical
      // RAM that the own-process RSS above cannot see, and jetsam enforces a
      // per-process ceiling far below physical memory. Reserve a fixed share
      // before trusting the physical-minus-RSS estimate so the llama context
      // never budgets for memory iOS will refuse to grant (production
      // symptom: an instant jetsam kill while loading or generating).
      if (!kIsWeb && Platform.isIOS) {
        freeRAM -= (totalRAM * 0.35).round();
      }

      // If freeRAM is negative or abnormally low, use a conservative budget.
      if (freeRAM <= 0) {
        freeRAM = 1024;
      }

      // Base the budget on device tier, then cap it by current free memory.
      int nCtx = 2048;
      if (totalRAM >= 8192) {
        nCtx = 8192;
      } else if (totalRAM >= 6144) {
        nCtx = 4096;
      } else {
        nCtx = 2048;
      }
      if (freeRAM < 1536) {
        nCtx = 1024;
      } else if (freeRAM < 3072 && nCtx > 2048) {
        nCtx = 2048;
      } else if (freeRAM < 5120 && nCtx > 4096) {
        nCtx = 4096;
      }

      debugPrint(
          "[OfflineService] RAM Status: total=$totalRAM MB, used=$usedRAM MB, free=$freeRAM MB");
      debugPrint(
          "[OfflineService] Computed Context: $nCtx tokens for offline model.");

      return nCtx;
    } catch (e) {
      debugPrint(
          "[OfflineService] Failed to query RAM, using safe default: $e");
      return 2048; // Safe fallback
    }
  }

  Future<bool> _loadingCacheModel(String path) async {
    if (_sessionProvider.isLocalModelLoaded) {
      return true;
    }

    if (_modelLoadCompleter != null) {
      return _modelLoadCompleter!.future;
    }

    if (path.isEmpty) {
      debugPrint("[OfflineService] Aborting cacheModel call: Path is empty.");
      return false;
    }

    if (!await File(path).exists()) {
      debugPrint(
          "[OfflineService] Critical Error: Model file not found at $path");
      _lastLoadFailureKind = _LoadFailureKind.fileNotFound;
      await _autoRemoveSelectedOfflineModel();
      return false;
    }

    _modelLoadCompleter = Completer<bool>();
    unawaited(_loadModelWithRetries(path));
    return _modelLoadCompleter!.future;
  }

  Future<void> _loadModelWithRetries(String path) async {
    bool loaded = false;

    // DYNAMIC CONTEXT SIZE based on device RAM
    final int nCtx = await _computeOptimalContextSize();

    // GPU Layers: On Android, forcing GPU can cause silent crashes if Vulkan/OpenCL is unsupported.
    // We pass 99 for iOS since Metal usually handles it well, but let's be careful on Android.
    int nGpu = 0;
    if (Platform.isIOS) {
      nGpu = 99;
    }

    final int logicalCores = Platform.numberOfProcessors;
    final int nThreads = OfflineCpuPolicy.threadCount(logicalCores);
    if (kDebugMode) {
      debugPrint('[OfflineService] ctx=$nCtx gpu=$nGpu '
          'threads=$nThreads logicalCores=$logicalCores');
    }

    _lastLoadFailureKind = _LoadFailureKind.none;

    try {
      for (var attempt = 1; attempt <= OfflineService._maxModelLoadRetries; attempt++) {
        // Fallback to CPU-only on retry if GPU fails (vital for Simulators/older devices)
        int currentGpu = attempt == 1 ? nGpu : 0;

        loaded = await _runSingleModelLoadAttempt(
          path: path,
          nCtx: nCtx,
          nGpu: currentGpu,
          nThreads: nThreads,
          attempt: attempt,
        );
        if (loaded) break;

        await _safeReleaseNativeModel();
        _sessionProvider.setLocalModelLoaded(false);

        // Smart abort: deterministic failures never recover by retrying.
        final kind = _lastLoadFailureKind;
        if (kind == _LoadFailureKind.fileNotFound) {
          // The file is gone — every retry would hit the same wall.
          debugPrint(
              "[OfflineService] File not found — aborting retries immediately.");
          break;
        }
        if (kind == _LoadFailureKind.engineLoad && attempt >= 2) {
          // The native engine rejected the file (e.g. an architecture this
          // llama build doesn't know). We already tried the CPU-only
          // fallback; do not burn attempts 3-5 (and 15s timeouts each).
          debugPrint(
              "[OfflineService] Deterministic engine load failure — stopping retries after GPU and CPU-only attempts.");
          break;
        }

        if (attempt < OfflineService._maxModelLoadRetries) {
          _retryTimer?.cancel();
          await _retryDelay(const Duration(milliseconds: 350));
        }
      }

      if (loaded) {
        _lastLoadFailureKind = _LoadFailureKind.none;
      } else {
        await _handleLoadFailureCleanup(path);
      }
    } catch (e) {
      debugPrint("[OfflineService] Model load retry loop failed: $e");
      loaded = false;
    }

    if (!loaded) {
      _sessionProvider.setLocalModelLoaded(false);
    }

    if (_modelLoadCompleter != null && !_modelLoadCompleter!.isCompleted) {
      _modelLoadCompleter!.complete(loaded);
    }
    _modelLoadCompleter = null;
  }

  Future<bool> _runSingleModelLoadAttempt({
    required String path,
    required int nCtx,
    required int nGpu,
    required int nThreads,
    required int attempt,
  }) async {
    debugPrint(
        "[OfflineService] Model load attempt $attempt/${OfflineService._maxModelLoadRetries}");
    _singleLoadAttemptCompleter = Completer<bool>();

    try {
      await OfflineService._llamaChannel.invokeMethod<void>('cacheModel', {
        'path': path,
        'nCtx': nCtx,
        'nGpu': nGpu,
        'nThreads': nThreads,
      });

      // Reduced timeout but also changed how fast we return
      return await _singleLoadAttemptCompleter!.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          _lastLoadFailureKind = _LoadFailureKind.timeout;
          debugPrint(
              "[OfflineService] Timeout while waiting for model load (attempt $attempt).");
          return false;
        },
      );
    } on PlatformException catch (e) {
      final String code = e.code;
      _lastLoadFailureKind = code == 'FILE_NOT_FOUND'
          ? _LoadFailureKind.fileNotFound
          : _LoadFailureKind.engineLoad;
      debugPrint(
          "[OfflineService] Failed to invoke 'cacheModel' (attempt $attempt, code: $code): ${e.message}");
      return false;
    } finally {
      _singleLoadAttemptCompleter = null;
    }
  }

  Future<void> _safeReleaseNativeModel() async {
    try {
      await OfflineService._llamaChannel.invokeMethod<void>('releaseModel');
    } catch (e) {
      debugPrint(
          "[OfflineService] releaseModel after failed load also failed: $e");
    }
  }

  /// Decides what happens after the model failed to load.
  ///
  /// Auto-uninstall is ONLY justified when the file itself is unusable
  /// (missing or structurally corrupt). A structurally valid GGUF is NEVER
  /// deleted: the failure then belongs to the engine (stale llama build,
  /// memory pressure, ...), and destroying a valid multi-hundred-MB download
  /// — forcing the user to re-download it — is strictly worse than keeping
  /// it and telling the user what happened.
  Future<void> _handleLoadFailureCleanup(String path) async {
    final bool plausible = await _isDownloadedGgufPlausible(path);
    if (!plausible) {
      debugPrint(
          "[OfflineService] File missing/corrupt after load failure — auto-uninstalling model record.");
      await _autoRemoveSelectedOfflineModel();
      return;
    }
    debugPrint(
        "[OfflineService] Load failed (kind: ${_lastLoadFailureKind.name}) but the GGUF file at '$path' is structurally valid. KEEPING the file — refusing destructive auto-uninstall.");
  }

  /// Cheap structural validation of a downloaded GGUF:
  ///   1. Must exist and be non-trivially sized.
  ///   2. Must start with the GGUF magic bytes and a plausible version.
  ///   3. Actual file size must roughly match the catalog's expected size.
  ///
  /// Returns false only when the file is provably unusable. On any
  /// unexpected I/O error it returns true — never delete on uncertainty.
  Future<bool> _isDownloadedGgufPlausible(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        return false;
      }
      final int length = await file.length();
      if (length < 1024) {
        return false;
      }

      final raf = await file.open(mode: FileMode.read);
      try {
        final magic = await raf.read(4);
        if (magic.length < 4) {
          return false;
        }
        // 'G', 'G', 'U', 'F'
        const ggufMagic = [0x47, 0x47, 0x55, 0x46];
        for (var i = 0; i < 4; i++) {
          if (magic[i] != ggufMagic[i]) {
            return false;
          }
        }

        final versionBytes = await raf.read(4);
        if (versionBytes.length == 4) {
          final int version = versionBytes[0] |
              (versionBytes[1] << 8) |
              (versionBytes[2] << 16) |
              (versionBytes[3] << 24);
          // GGUF v1 (legacy), v2 and v3 are the known-good versions.
          if (version < 1 || version > 3) {
            return false;
          }
        }
      } finally {
        await raf.close();
      }

      // Expected size from the catalog (in MB). A tolerant 15% window
      // covers decimal-MB vs MiB listing ambiguities.
      final int? expectedMB = _sessionProvider.selectedModel?.size;
      if (expectedMB != null && expectedMB > 0) {
        final int expectedBytes = expectedMB * 1024 * 1024;
        final double tolerance = expectedBytes * 0.15;
        if ((length - expectedBytes).abs() > tolerance) {
          debugPrint(
              "[OfflineService] Size mismatch: expected ~$expectedBytes bytes (catalog $expectedMB MB), got $length bytes.");
          return false;
        }
      }

      return true;
    } catch (e) {
      debugPrint("[OfflineService] GGUF validation error (keeping file): $e");
      return true;
    }
  }

  Future<void> _autoRemoveSelectedOfflineModel() async {
    final selected = _sessionProvider.selectedModel;
    if (selected == null || selected.isServerSide) {
      return;
    }

    try {
      final removed = await ModelRemoveService.uninstallDownloadedModel(
        id: selected.id,
        title: selected.displayTitle,
      );
      if (removed) {
        _sessionProvider.removeDownloadedModel(selected.id);
      }
      debugPrint(
          "[OfflineService] Auto-uninstall after failed loads for ${selected.id}: $removed");
    } catch (e) {
      debugPrint("[OfflineService] Auto-uninstall failed: $e");
    }
  }

  Future<void> _loadingReleaseModel() async {
    debugPrint("[OfflineService] Invoking 'releaseModel'.");
    // Fix: Ensure any active generation is stopped before releasing memory/file handle.
    await stopGeneration();
    // The native context is going away — no stream can be active afterwards.
    _isNativeStreamActive = false;
    _acceptingNativeEvents = false;
    await OfflineService._llamaChannel.invokeMethod('releaseModel');
    _sessionProvider.setLocalModelLoaded(false);
    if (_modelLoadCompleter != null && !_modelLoadCompleter!.isCompleted) {
      _modelLoadCompleter!.complete(false);
    }
    if (_singleLoadAttemptCompleter != null &&
        !_singleLoadAttemptCompleter!.isCompleted) {
      _singleLoadAttemptCompleter!.complete(false);
    }
    _modelLoadCompleter = null;
    _singleLoadAttemptCompleter = null;
  }
}
