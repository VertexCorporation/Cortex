// lib/axon/inbox/logic/general.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../cache.dart';

import 'package:cortex/axon/inbox/logic/search_hit.dart';

import '../../../chat/providers/conversation.dart';

import '../../../chat/services/storage.dart';
import '../../../l10n/app_localizations.dart';
import '../../../library/backend/data/service.dart';
import '../../../main.dart';
import '../../../notifications/introvert.dart';
import '../../../arts/provider.dart';
import 'manager.dart';

part 'general/updates.dart';
part 'general/conversations.dart';

class InboxViewModel extends ChangeNotifier {
  final ModelService _modelService;
  final IntrovertNotificationService _notificationService;

  final Map<String, ConversationManager> _conversationManagers = {};
  List<String> _allConversationIDs = [];
  List<String> _filteredConversationIDs = [];
  List<SearchHit> searchHits = []; // [NEW] Advanced search hits

  bool _isLoading = true;
  String _currentSearchQuery = "";
  StreamSubscription<Map<String, dynamic>>? _lastMessageSubscription;
  StreamSubscription<Set<String>>? _externalChangeSubscription;
  StreamSubscription<Map<String, String>>? _titleSubscription;
  StreamSubscription<void>? _conversationResetSubscription;
  String _currentLangCode = 'en';
  Timer? _searchDebounce;

  // Selection Mode Features
  bool _isSelectionMode = false;
  final Set<String> _selectedIDs = {};

  bool get isSelectionMode => _isSelectionMode;
  Set<String> get selectedIDs => _selectedIDs;

  void toggleSelectionMode() {
    _isSelectionMode = !_isSelectionMode;
    if (!_isSelectionMode) {
      _selectedIDs.clear();
    }
    notifyListeners();
  }

  void setSelectionMode(bool value) {
    if (_isSelectionMode == value) return;
    _isSelectionMode = value;
    if (!_isSelectionMode) {
      _selectedIDs.clear();
    }
    notifyListeners();
  }

  void toggleSelectConversation(String id) {
    if (_selectedIDs.contains(id)) {
      _selectedIDs.remove(id);
    } else {
      _selectedIDs.add(id);
    }
    notifyListeners();
  }

  void selectAllConversations() {
    _selectedIDs.addAll(_filteredConversationIDs);
    notifyListeners();
  }

  void clearSelection() {
    _selectedIDs.clear();
    notifyListeners();
  }

  Future<void> deleteSelectedConversations() async {
    if (_selectedIDs.isEmpty) return;

    final idsToDelete = List<String>.from(_selectedIDs);

    _isSelectionMode = false;
    _selectedIDs.clear();
    notifyListeners();

    final BuildContext? context = mainScreenKey.currentContext;
    String? activeId;
    if (context != null) {
      activeId = Provider.of<ConversationProvider>(
        context,
        listen: false,
      ).conversationID;
    }

    bool activeDeleted = false;

    for (final id in idsToDelete) {
      final manager = _conversationManagers[id];
      if (manager == null) continue;

      if (activeId == id) {
        activeDeleted = true;
      }

      _allConversationIDs.remove(id);
      _filteredConversationIDs.remove(id);
      manager.setDeleted(true);
    }

    notifyListeners();

    if (activeDeleted) {
      mainScreenKey.currentState?.startNewConversation(closeSidebar: false);
    }

    await Future.delayed(const Duration(milliseconds: 350));

    for (final id in idsToDelete) {
      final manager = _conversationManagers.remove(id);
      manager?.dispose();
      _cleanupMediaFiles(id);
      await ChatStorageService.deleteConversation(id);
    }

    _updateConversationCache();

    try {
      final ctx = mainScreenKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Provider.of<ArtsProvider>(ctx, listen: false).refresh();
      }
    } catch (e) {
      debugPrint('[InboxViewModel] Arts refresh after bulk delete failed: $e');
    }

    notifyListeners();
  }

  bool get isLoading => _isLoading;

  List<String> get conversations => _filteredConversationIDs;

  Map<String, ConversationManager> get conversationManagers =>
      _conversationManagers;

  InboxViewModel({
    required this._modelService,
    required this._notificationService,
  });

  Future<void> initialize(String langCode) async {
    _currentLangCode = langCode;
    _loadFromCache();
    _listenForLastMessageUpdates();
    await loadConversations(langCode: langCode);
  }

  @override
  void dispose() {
    _searchVersion++;
    _searchDebounce?.cancel();
    _lastMessageSubscription?.cancel();
    _externalChangeSubscription?.cancel();
    _titleSubscription?.cancel();
    _conversationResetSubscription?.cancel();
    for (var manager in _conversationManagers.values) {
      manager.dispose();
    }
    super.dispose();
  }

  int _searchVersion = 0;
  String appliedQuery = '';
  int searchSession = 0;
  void filterConversations(String query) {
    _searchVersion++;
    _currentSearchQuery = query.trim().toLowerCase();

    // Debounce search to prevent UI freezing on typing
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _applyFilter();
    });
  }

  static int compareConversationManagers(
    ConversationManager a,
    ConversationManager b,
  ) {
    // 1. Starred items go to top
    if (a.isStarred != b.isStarred) {
      return a.isStarred ? -1 : 1;
    }

    // 1.1 If both are starred, sort by 'Recently Starred' (Newest Starred First)
    if (a.isStarred && b.isStarred) {
      final dateA = a.starredDate ?? DateTime(0);
      final dateB = b.starredDate ?? DateTime(0);
      // Newest starred first (descending by starred date)
      final comparison = dateB.compareTo(dateA);
      if (comparison != 0) return comparison;
      return a.conversationID.compareTo(b.conversationID);
    }

    // 2. Then sort by Date (Newest first)
    final dateComparison = b.lastMessageDate.compareTo(a.lastMessageDate);
    if (dateComparison != 0) return dateComparison;

    // 3. Deterministic tiebreaker. Dart's List.sort is NOT stable, and
    // conversations without visible messages all share lastMessageDate == 0
    // (conversations.lastMessageDate defaults to 0 in the schema and its
    // migration). Without a total order, that tie group reshuffles on every
    // sort — the reported "conversations randomly reordering" bug. IDs are
    // unique and stable, so this makes the sort a pure function of state.
    return a.conversationID.compareTo(b.conversationID);
  }

  Future<void> refreshIfNeeded() => _updatesRefreshIfNeeded();

  // Serializes background reloads triggered by stream events so a rapid
  // event burst (first message + AI completion + title rename within the
  // first seconds of a new chat) cannot overlap two full reloads and
  // momentarily resurrect a stale ordering.
  bool _isBackgroundReloadRunning = false;
  bool _backgroundReloadPending = false;

  Future<void> loadConversations({
    required String langCode,
    bool isReload = false,
  }) => _conversationsLoadConversations(langCode: langCode, isReload: isReload);

  Future<void> deleteConversation(String conversationID) =>
      _conversationsDeleteConversation(conversationID);

  Future<void> editConversation(String conversationID, String newTitle) async {
    final trimmedTitle = newTitle.trim();
    debugPrint(
      "[AxonRename] requested id=$conversationID title='$trimmedTitle'",
    );

    final manager = _conversationManagers[conversationID];
    final context = mainScreenKey.currentContext;
    final l10n = context != null ? AppLocalizations.of(context) : null;

    if (trimmedTitle.isEmpty) {
      debugPrint("[AxonRename] rejected empty title for id=$conversationID");
      return;
    }

    if (manager == null) {
      debugPrint("[AxonRename] manager missing for id=$conversationID");
      return;
    }

    final persistedTitle = await ChatStorageService.renameConversation(
      conversationID,
      trimmedTitle,
      source: 'axon_manual',
    );

    if (persistedTitle == null) {
      debugPrint("[AxonRename] persist failed for id=$conversationID");
      _notificationService.showNotification(
        message: l10n?.requestFailed ?? "An error occurred, please try again.",
        type: NotificationType.error,
      );
      return;
    }

    manager.updateConversationTitle(persistedTitle);

    if (context != null && context.mounted) {
      final conversationProvider = Provider.of<ConversationProvider>(
        context,
        listen: false,
      );
      if (conversationProvider.conversationID == conversationID) {
        conversationProvider.updateConversationTitle(persistedTitle);
        debugPrint("[AxonRename] active conversation title updated in memory.");
      }
    }

    if (_currentSearchQuery.isEmpty) {
      notifyListeners();
    } else {
      await _applyFilter();
    }

    _updateConversationCache();

    debugPrint("[AxonRename] completed id=$conversationID");
  }

  static const maxPinnedChats = 10;

  bool get selectedPinned =>
      selectedIDs.isNotEmpty &&
      selectedIDs.every((id) => _conversationManagers[id]?.isStarred == true);
  Future<bool> toggleSelectedPins() =>
      _setPins(selectedIDs.toList(), !selectedPinned);
  Future<bool> togglePinStatus(String id) =>
      _setPins([id], _conversationManagers[id]?.isStarred != true);

  Future<bool> _setPins(List<String> ids, bool pin) async {
    final changes = ids
        .map((id) => _conversationManagers[id])
        .whereType<ConversationManager>()
        .where((m) => m.isStarred != pin)
        .toList();
    if (changes.isEmpty ||
        (pin &&
            _conversationManagers.values.where((m) => m.isStarred).length +
                    changes.length >
                maxPinnedChats)) {
      return false;
    }
    for (final m in changes) {
      m.setStarred(pin);
    }
    _sortConversations();
    _updateConversationCache();
    await Future.wait(
      changes.map((m) => ChatStorageService.setStarred(m.conversationID, pin)),
    );
    return true;
  }

  void _updateConversationCache() {
    CacheService.set(
      CacheKey.conversationManagers,
      Map.of(_conversationManagers),
    );
    CacheService.set(CacheKey.conversationOrder, List.of(_allConversationIDs));
  }

  void _publishChanges() => notifyListeners();
}

/// Lightweight data class for batching model snapshot SQL writes.
class _SnapshotUpdate {
  final String convID;
  final String modelTitle;
  final String modelImagePath;

  const _SnapshotUpdate({
    required this.convID,
    required this.modelTitle,
    required this.modelImagePath,
  });
}
