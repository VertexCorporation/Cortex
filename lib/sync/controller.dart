// lib/sync/controller.dart
//
// App-facing state for Settings > Data & Sync. Owns the SyncEngine for the
// signed-in account and decides WHEN to sync, always cheaply:
//
//   * app start and resume (at most every 5 minutes),
//   * a few seconds after local chat writes (debounced),
//   * when connectivity comes back with work queued,
//   * when the app goes to background with work queued,
//   * when the user taps "Sync now".
//
// There are no Firestore listeners; between those moments the app costs
// nothing in reads.

import 'package:cortex/security/media_vault.dart';
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../chat/services/database.dart';
import '../chat/services/storage.dart';
import 'engine.dart';
import 'export.dart';
import 'open_conversation.dart';
import 'preferences.dart';
import 'remote.dart';
import 'storage_usage.dart';

enum SyncPhase {
  disabled,
  idle,
  syncing,
  waitingForWifi,
  offline,
  error,
  signedOut,
}

class SyncController extends ChangeNotifier with WidgetsBindingObserver {
  // Availability only. Uploads still require the current account's consent.
  static const cloudAvailable = bool.fromEnvironment(
    'CORTEX_CLOUD_SYNC',
    defaultValue: true,
  );
  SyncController({
    FirebaseAuth? auth,
    Connectivity? connectivity,
    SyncRemote Function(String uid, String deviceId)? remoteFactory,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _connectivity = connectivity ?? Connectivity(),
       _remoteFactory =
           remoteFactory ??
           ((uid, deviceId) =>
               FirestoreSyncRemote(uid: uid, deviceId: deviceId));

  final FirebaseAuth _auth;
  final Connectivity _connectivity;
  final SyncRemote Function(String uid, String deviceId) _remoteFactory;

  static const Duration _resumeMinInterval = Duration(minutes: 5);
  static const Duration _localChangeDebounce = Duration(seconds: 10);
  static const Duration _periodicCheck = Duration(minutes: 3);

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _netSub;
  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<Map<String, String>>? _titleSub;
  Timer? _debounce;
  Timer? _periodic;
  String? _lastOpenConversation;
  bool _started = false;
  bool _disposed = false;

  String? _uid;
  SyncPreferences _prefs = SyncPreferences.defaults();
  SyncEngine? _engine;
  SyncRemote? _remote;
  Future<void> _bindTail = Future<void>.value();

  SyncPhase _phase = SyncPhase.signedOut;
  String? _lastError;
  int _pending = 0;
  bool _busy = false;
  List<ConnectivityResult> _network = const [];

  StorageUsage _localUsage = StorageUsage.empty;
  RemoteState? _cloudUsage;
  bool _loadingUsage = false;

  // ---------------------------------------------------------------- getters
  SyncPhase get phase => _phase;
  String? get lastError => _lastError;
  int get pendingChanges => _pending;
  bool get isBusy => _busy;
  bool get isSignedIn =>
      _uid != null && _valid(_epoch) && _auth.currentUser?.isAnonymous == false;
  bool get enabled => _prefs.enabled;
  bool get wifiOnly => _prefs.wifiOnly;
  bool get syncChats => _prefs.syncChats;
  bool get syncMedia => _prefs.syncMedia;
  DateTime? get lastSuccessAt => _prefs.lastSuccessAt;
  StorageUsage get localUsage => _localUsage;
  RemoteState? get cloudUsage => _cloudUsage;
  bool get isLoadingUsage => _loadingUsage;

  // -------------------------------------------------------------- lifecycle

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _authSub = _auth.authStateChanges().listen((user) {
      // Keep the chain alive even if one bind fails.
      _bindTail = _bindTail
          .then((_) => _bindAccount(user?.uid))
          .catchError((Object e) => debugPrint('[Sync] account bind failed'));
    });
    _netSub = _connectivity.onConnectivityChanged.listen((results) {
      final wasOnline = _isOnline(_network);
      _network = results;
      if (!wasOnline && _isOnline(results) && _pending > 0) {
        unawaited(syncNow());
      } else {
        _refreshPhase();
      }
    });
    unawaited(_connectivity.checkConnectivity().then((r) => _network = r));
    _msgSub = ChatStorageService.lastMsgStream.listen((_) => _scheduleSoon());
    _titleSub = ChatStorageService.titleStream.listen((_) => _scheduleSoon());
    OpenConversationTracker.current.addListener(_onOpenConversationChanged);
    _periodic = Timer.periodic(_periodicCheck, (_) => _periodicTick());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    OpenConversationTracker.current.removeListener(_onOpenConversationChanged);
    _authSub?.cancel();
    _netSub?.cancel();
    _msgSub?.cancel();
    _titleSub?.cancel();
    _debounce?.cancel();
    _periodic?.cancel();
    _engine?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_prefs.enabled) return;
    if (state == AppLifecycleState.resumed) {
      final last = _prefs.lastSuccessAt;
      if (last == null ||
          DateTime.now().difference(last) > _resumeMinInterval) {
        unawaited(syncNow());
      }
    } else if (state == AppLifecycleState.paused) {
      // Flush queued work before the OS may suspend us.
      unawaited(
        _updatePending().then((_) {
          if (_pending > 0) unawaited(syncNow());
        }),
      );
    }
  }

  int _epoch = 0;
  bool _valid(int epoch) =>
      !_disposed && _epoch == epoch && _auth.currentUser?.uid == _uid;

  Future<void> _bindAccount(String? uid) async {
    if (_disposed || _auth.currentUser?.uid != uid) return;
    if (uid == _uid && _engine != null) return;
    final epoch = ++_epoch;
    _debounce?.cancel();
    _pending = 0;
    _lastError = null;
    _busy = _loadingUsage = false;
    _prefs = SyncPreferences.defaults();
    final switching = _uid != null && _uid != uid;
    _engine?.dispose();
    _engine = null;
    _remote = null;
    _cloudUsage = null;
    _localUsage = StorageUsage.empty;
    _uid = uid;

    // Each account has its own SQLite file (see DbHelper.bindAccount).
    await MediaVault.clear();
    if (!_valid(epoch)) return;
    await DbHelper().bindAccount(uid);
    if (!_valid(epoch)) return;
    if (switching) {
      ChatStorageService.notifyExternalChange(const {}, clearFirst: true);
    }

    if (uid == null) {
      _prefs = SyncPreferences.defaults();
      _phase = SyncPhase.signedOut;
      _notify();
      return;
    }

    final prefs = await SyncPreferences.load(uid);
    if (!_valid(epoch)) return;
    _prefs = prefs;
    if (!cloudAvailable || !isSignedIn) _prefs.enabled = false;
    final deviceId = await SyncPreferences.deviceId();
    if (!_valid(epoch)) return; // superseded while loading
    _remote = _remoteFactory(uid, deviceId);
    _engine = SyncEngine(
      uid: uid,
      remote: _remote!,
      prefs: _prefs,
      database: () async {
        if (!_valid(epoch)) throw StateError('Inactive account');
        final db = await DbHelper().db;
        if (!_valid(epoch) || DbHelper().accountId != uid) {
          throw StateError('Account changed');
        }
        return db;
      },
      mediaDirectory: StorageUsageService.syncedMediaDirectory,
      onLocalDataChanged: (ids, {bool reset = false}) {
        if (_valid(epoch)) ChatStorageService.notifyExternalChange(ids);
      },
    );
    try {
      await _engine!.applyCaptureFlag();
    } catch (e) {
      debugPrint('[Sync] could not apply capture flag');
    }
    await _updatePending();
    _refreshPhase();
    if (_prefs.enabled) unawaited(syncNow());
  }

  // ------------------------------------------------------------ scheduling

  void _scheduleSoon() {
    if (!_prefs.captureActive) return;
    _debounce?.cancel();
    _debounce = Timer(_localChangeDebounce, () => unawaited(syncNow()));
  }

  Future<void> _periodicTick() async {
    if (!_prefs.captureActive || _busy) return;
    await _updatePending();
    if (_pending > 0) await syncNow();
  }

  void _onOpenConversationChanged() {
    final previous = _lastOpenConversation;
    _lastOpenConversation = OpenConversationTracker.current.value;
    if (previous != null && previous != _lastOpenConversation) {
      unawaited(
        _engine?.applyDeferred(previous).catchError((Object e) {
          debugPrint('[Sync] applyDeferred failed');
        }),
      );
      _scheduleSoon(); // push what was written while the chat was open
    }
  }

  bool _isOnline(List<ConnectivityResult> r) =>
      r.isNotEmpty && !r.every((c) => c == ConnectivityResult.none);

  bool _isUnmetered(List<ConnectivityResult> r) =>
      r.contains(ConnectivityResult.wifi) ||
      r.contains(ConnectivityResult.ethernet);

  /// Runs one sync cycle if allowed. Returns false when it could not run.
  Future<bool> syncNow({bool manual = false}) async {
    final engine = _engine;
    if (!cloudAvailable ||
        !isSignedIn ||
        engine == null ||
        !_prefs.captureActive) {
      return false;
    }
    if (_busy) return true;
    final epoch = _epoch;
    final network = await _connectivity.checkConnectivity();
    if (!_valid(epoch) || _busy || !_prefs.captureActive) return false;
    _network = network;
    if (!_isOnline(_network)) {
      _setPhase(SyncPhase.offline);
      return false;
    }
    if (_prefs.wifiOnly && !_isUnmetered(_network)) {
      _setPhase(SyncPhase.waitingForWifi);
      return false;
    }
    _busy = true;
    _lastError = null;
    _setPhase(SyncPhase.syncing);
    try {
      await engine.run(manual: manual);
      if (!_valid(epoch)) return false;
      _setPhase(SyncPhase.idle);
      return true;
    } on SyncPermanentError catch (e) {
      if (!_valid(epoch)) return false;
      _lastError = switch (e.message) {
        'permission-denied' ||
        'unauthenticated' ||
        'invalid-argument' ||
        'resource-exhausted' => e.message,
        _ => 'sync-rejected',
      };
      _setPhase(SyncPhase.error);
      return false;
    } catch (e) {
      // Network/transient: queued items already have a back-off; the next
      // trigger retries.
      if (!_valid(epoch)) return false;
      _lastError = e is FirebaseException ? e.code : 'sync-failed';
      _setPhase(SyncPhase.error);
      return false;
    } finally {
      if (_valid(epoch)) {
        _busy = false;
        await _updatePending();
        _notify();
      }
    }
  }

  // --------------------------------------------------------------- settings

  Future<void> setEnabled(bool value, {bool keepCloudData = true}) async {
    final engine = _engine;
    final uid = _uid;
    if (value && (!cloudAvailable || !isSignedIn)) return;
    if (engine == null || uid == null || value == _prefs.enabled) return;
    final prefs = _prefs;
    await _runBusy(() async {
      prefs.enabled = value;
      if (value) {
        try {
          // Persist opt-in only after reading the server wipe epoch.
          await engine.enable();
        } catch (_) {
          // e.g. offline while reading the server state: stay off.
          prefs.enabled = false;
          await prefs.save(uid);
          await engine.applyCaptureFlag();
          rethrow;
        }
      } else {
        await prefs.save(uid);
        await engine.disable();
        if (!keepCloudData) await engine.deleteCloudOnly();
      }
    });
    _refreshPhase();
    if (value) unawaited(syncNow(manual: true));
  }

  Future<void> setWifiOnly(bool value) async {
    final uid = _uid;
    if (uid == null) return;
    _prefs.wifiOnly = value;
    await _prefs.save(uid);
    _refreshPhase();
    if (!value && _pending > 0) unawaited(syncNow());
  }

  Future<void> setSyncChats(bool value) async {
    final engine = _engine;
    final uid = _uid;
    if (engine == null || uid == null) return;
    _prefs.syncChats = value;
    await _prefs.save(uid);
    if (value && _prefs.enabled) {
      await engine.enable(); // catch up on what changed while paused
      unawaited(syncNow());
    } else {
      await engine.disable();
    }
    _refreshPhase();
  }

  Future<void> setSyncMedia(bool value) async {
    final engine = _engine;
    final uid = _uid;
    if (engine == null || uid == null) return;
    _prefs.syncMedia = value;
    await _prefs.save(uid);
    if (value && _prefs.captureActive) {
      await engine.enqueueMessagesWithMedia();
      unawaited(syncNow());
    }
    _notify();
  }

  // ------------------------------------------------------------ storage UI

  Future<void> refreshUsage({bool includeCloud = true}) async {
    if (_loadingUsage) return;
    final epoch = _epoch;
    _loadingUsage = true;
    _notify();
    try {
      final usage = await StorageUsageService.scan();
      if (!_valid(epoch)) return;
      _localUsage = usage;
      final remote = _remote;
      if (includeCloud && remote != null && _prefs.enabled) {
        try {
          final usage = await remote.readState();
          if (_valid(epoch)) _cloudUsage = usage;
        } catch (e) {
          debugPrint('[Sync] cloud usage unavailable');
        }
      }
    } finally {
      if (_epoch == epoch) _loadingUsage = false;
      _notify();
    }
  }

  Future<int> clearCache({Iterable<String> keep = const []}) async {
    final freed = await StorageUsageService.clearCache(keep: keep);
    unawaited(refreshUsage(includeCloud: false));
    return freed;
  }

  Future<String> exportData() async {
    final epoch = _epoch;
    if (!_valid(epoch)) throw StateError('Account changed');
    return ChatExportService.exportAll(
      owner: _uid,
      active: () => _valid(epoch),
    );
  }

  // ------------------------------------------------------ destructive ops

  Future<void> deleteLocalOnly() async {
    final engine = _engine;
    if (engine == null) return;
    await _runBusy(engine.deleteLocalOnly);
    unawaited(refreshUsage(includeCloud: false));
  }

  Future<void> deleteCloudOnly() async {
    if (!cloudAvailable) throw StateError("Cloud sync unavailable");
    final engine = _engine;
    if (engine == null) return;
    await _runBusy(engine.deleteCloudOnly);
    _cloudUsage = const RemoteState();
    _refreshPhase();
  }

  Future<void> deleteEverywhere() async {
    if (!cloudAvailable) throw StateError("Cloud sync unavailable");
    final engine = _engine;
    if (engine == null) return;
    await _runBusy(engine.deleteEverywhere);
    _cloudUsage = const RemoteState();
    unawaited(refreshUsage(includeCloud: false));
  }

  // ---------------------------------------------------------------- utils

  Future<void> _runBusy(Future<void> Function() op) async {
    final epoch = _epoch;
    if (!_valid(epoch) || _busy) throw StateError('Inactive or busy account');
    _busy = true;
    _notify();
    try {
      await op();
      if (!_valid(epoch)) throw StateError('Account changed');
      _lastError = null;
    } finally {
      if (_valid(epoch)) {
        _busy = false;
        await _updatePending();
        _notify();
      }
    }
  }

  Future<void> _updatePending() async {
    final engine = _engine;
    if (engine == null) {
      _pending = 0;
      return;
    }
    try {
      _pending = await engine.pendingCount();
    } catch (_) {}
  }

  void _refreshPhase() {
    if (_uid == null) {
      _setPhase(SyncPhase.signedOut);
    } else if (!_prefs.captureActive) {
      _setPhase(SyncPhase.disabled);
    } else if (_phase == SyncPhase.disabled || _phase == SyncPhase.signedOut) {
      _setPhase(SyncPhase.idle);
    } else {
      _notify();
    }
  }

  void _setPhase(SyncPhase phase) {
    _phase = phase;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
