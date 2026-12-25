part of '../general.dart';

extension _InboxViewModelUpdates on InboxViewModel {
  // FEATURE: Deep Search Implementation with DB Query
  Future<void> _applyFilter() async {
    final version = ++_searchVersion;
    if (_currentSearchQuery.isEmpty) {
      _filteredConversationIDs = List.from(_allConversationIDs);
      searchHits = [];
    } else {
      // For short queries, we still only filter titles to avoid DB spam
      if (_currentSearchQuery.length >= 2) {
        final hits = await ChatStorageService.searchMessagesDeep(
          _currentSearchQuery,
        );
        if (version != _searchVersion) return;
        searchHits = hits;
      } else {
        searchHits = [];
      }

      // We also keep the title match functionality for the normal filtered list
      _filteredConversationIDs = _allConversationIDs.where((id) {
        final manager = _conversationManagers[id];
        if (manager == null) return false;

        return manager.conversationTitle.toLowerCase().contains(
          _currentSearchQuery,
        );
      }).toList();
    }
    appliedQuery = _currentSearchQuery;
    _publishChanges();
  }

  void _sortConversations() {
    // Only sort the all list; filter is derived from it.
    _allConversationIDs.sort((a, b) {
      final managerA = _conversationManagers[a];
      final managerB = _conversationManagers[b];
      if (managerA == null || managerB == null) return 0;
      return InboxViewModel.compareConversationManagers(managerA, managerB);
    });

    // Re-apply filter immediately to reflect sort order changes
    if (_currentSearchQuery.isEmpty) {
      _filteredConversationIDs = List.from(_allConversationIDs);
      _publishChanges();
    } else {
      // If searching, no need to re-query DB, just re-filter in memory logic if needed
      // but easiest is to just let the existing filtered list stay or re-run filter.
      // For simplicity, we just notify unless we want real-time sort during search.
      _applyFilter();
    }
  }

  void _loadFromCache() {
    final cachedManagers = CacheService.get<Map<String, ConversationManager>>(
      CacheKey.conversationManagers,
    );
    final cachedOrder = CacheService.get<List<String>>(
      CacheKey.conversationOrder,
    );

    if (cachedManagers != null && cachedOrder != null) {
      _conversationManagers.addAll(cachedManagers);
      _allConversationIDs = cachedOrder;
      // Initialize filtered list with all
      _filteredConversationIDs = List.from(_allConversationIDs);
      _isLoading = false;
      _publishChanges();
    }
  }

  Future<void> _updatesRefreshIfNeeded() async {
    await loadConversations(langCode: _currentLangCode, isReload: true);
  }

  void _listenForLastMessageUpdates() {
    _titleSubscription?.cancel();
    _titleSubscription = ChatStorageService.titleStream.listen((update) async {
      final String convId = update["id"] as String;
      final String newTitle = update["title"] as String;
      final manager = _conversationManagers[convId];
      debugPrint(
        "[AxonRename.Stream] title update received id=$convId hasManager=${manager != null} title='$newTitle'",
      );
      if (manager != null) {
        manager.updateConversationTitle(newTitle);
        // Force refresh the list view just in case the tile rebuilds based on it
        _publishChanges();
        _updateConversationCache();
      } else {
        await _handleUnknownConversationEvent(convId, newTitle: newTitle);
      }
    });

    _lastMessageSubscription?.cancel();
    _lastMessageSubscription = ChatStorageService.lastMsgStream.listen((
      update,
    ) async {
      final String convId = update['convId'] as String;
      final manager = _conversationManagers[convId];

      if (manager == null) {
        // A message was just persisted for a conversation the inbox has
        // never seen (a brand-new chat's first message). Insert it
        // immediately instead of waiting for a full reload — see
        // [_handleUnknownConversationEvent].
        await _handleUnknownConversationEvent(convId);
        return;
      }

      manager.updateLastMessage(
        update['text'] as String? ?? '',
        update['photoPath'] as String? ?? '',
        DateTime.fromMillisecondsSinceEpoch(update['ts'] as int),
      );

      _sortConversations();
    });

    _conversationResetSubscription?.cancel();
    _conversationResetSubscription = ChatStorageService.conversationResetStream
        .listen((_) {
          _clearConversationsAfterStorageReset();
        });

    // Cloud sync / account switch wrote to the database behind the UI.
    _externalChangeSubscription?.cancel();
    _externalChangeSubscription = ChatStorageService.externalChangeStream
        .listen((_) {
          _reloadInBackground();
        });
  }

  Future<void> _reloadInBackground() async {
    if (_isBackgroundReloadRunning) {
      _backgroundReloadPending = true;
      return;
    }
    _isBackgroundReloadRunning = true;
    try {
      await loadConversations(langCode: _currentLangCode, isReload: true);
    } finally {
      _isBackgroundReloadRunning = false;
      if (_backgroundReloadPending) {
        _backgroundReloadPending = false;
        await _reloadInBackground();
      }
    }
  }

  /// Handles a stream event for a conversation the inbox has not seen yet —
  /// typically the FIRST message of a brand-new chat.
  ///
  /// The previous implementation awaited a full [loadConversations] reload,
  /// which first awaits `ModelService.getModels()` — a network round-trip on
  /// a cold catalog. During that window (hundreds of ms to seconds) the new
  /// chat was completely invisible in Axon: the reported "new chats don't
  /// appear at the top" symptom. Instead, materialize the manager directly
  /// from the already-committed DB row (the stream event only fires after
  /// the insert commits), insert it at the top immediately, then reconcile
  /// everything else with a background reload.
  Future<void> _handleUnknownConversationEvent(
    String convId, {
    String? newTitle,
  }) async {
    if (_conversationManagers.containsKey(convId)) {
      // Another event won the race while we were awaiting I/O.
      if (newTitle != null) {
        _conversationManagers[convId]?.updateConversationTitle(newTitle);
        _publishChanges();
      }
      return;
    }

    final optimistic = await ConversationManager.fromId(
      convId,
      langCode: _currentLangCode,
      modelService: _modelService,
    );

    if (optimistic == null) {
      debugPrint(
        '[Axon] Could not materialize conversation $convId from the '
        'DB row; falling back to full reload.',
      );
      await _reloadInBackground();
      return;
    }

    if (newTitle != null) {
      optimistic.updateConversationTitle(newTitle);
    }

    _conversationManagers[convId] = optimistic;
    if (!_allConversationIDs.contains(convId)) {
      _allConversationIDs.add(convId);
    }
    _sortConversations();
    _updateConversationCache();
    debugPrint(
      '[Axon] Optimistic insert: conversation $convId ('
      'lastMessageDate=${optimistic.lastMessageDate}) shown at the top of '
      'the inbox immediately.',
    );
    _publishChanges();

    // Reconcile the rest of the list (snippets, removals, snapshot updates)
    // off the critical path.
    await _reloadInBackground();
  }

  void _clearConversationsAfterStorageReset() {
    for (final manager in _conversationManagers.values) {
      manager.dispose();
    }

    _conversationManagers.clear();
    _allConversationIDs = [];
    _filteredConversationIDs = [];
    _isLoading = false;
    _searchDebounce?.cancel();
    _searchVersion++;
    searchSession++;
    searchHits = [];
    appliedQuery = '';
    _currentSearchQuery = '';

    final context = mainScreenKey.currentContext;
    if (context != null) {
      Provider.of<ConversationProvider>(
        context,
        listen: false,
      ).clearConversation();
    }

    CacheService.invalidateConversationCache();
    _updateConversationCache();
    _publishChanges();
  }
}
