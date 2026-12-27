part of '../controller.dart';

extension _SyncControllerAccount on SyncController {
  Future<void> _bindAccount(String? uid) async {
    if (_disposed || _auth.currentUser?.uid != uid) return;
    final anonymous = _auth.currentUser?.isAnonymous ?? false;
    if (uid == _uid && _engine != null && _boundAnonymous == anonymous) return;
    _boundAnonymous = anonymous;
    final epoch = ++_epoch;
    _debounce?.cancel();
    _pending = 0;
    _lastError = null;
    _busy = _loadingUsage = false;
    _prefs = SyncPreferences.defaults();
    final switching = _uid != uid;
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
    if (!SyncController.cloudAvailable || !isSignedIn) _prefs.enabled = false;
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
    _debounce = Timer(SyncController._localChangeDebounce, () => unawaited(syncNow()));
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
}
