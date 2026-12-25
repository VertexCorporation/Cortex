part of '../general.dart';

dynamic _tryJsonDecode(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return null;
  }
}

extension _InboxViewModelConversations on InboxViewModel {
  Future<void> _conversationsLoadConversations({
    required String langCode,
    bool isReload = false,
  }) async {
    // PERF FIX: Only show skeleton loading if we truly have nothing to display.
    // If cache already populated the list, skip the skeleton entirely — users
    // see real data while we silently refresh from DB in the background.
    if (_conversationManagers.isEmpty && !isReload) {
      _isLoading = true;
      _publishChanges();
    }

    try {
      await _modelService.getModels(langCode: langCode);

      // OPTIMIZED: Fetch everything in one go (No N+1)
      final rows = await ChatStorageService.getConversationsWithLastMessage();

      // PERF FIX: Incremental update instead of clear+rebuild.
      // Build a fresh set from DB, then reconcile with existing managers
      // to avoid destroying and recreating identical objects (prevents flicker).
      final Set<String> freshIds = {};
      final List<_SnapshotUpdate> pendingSnapshotUpdates = [];

      for (final row in rows) {
        final convID = row['id'] as String;

        // Safety check if DB returns duplicates (unlikely with primary key but good practice)
        if (freshIds.contains(convID)) continue;

        freshIds.add(convID);

        // If manager already exists, update its last-message snapshot in place
        // so the sort order stays accurate after a reload triggered by a new message.
        if (_conversationManagers.containsKey(convID)) {
          final existing = _conversationManagers[convID]!;
          final String? lastMsgTextExisting = row['lastMessageText'] as String?;
          final String? lastMsgPhotoExisting =
              row['lastMessagePhoto'] as String?;
          final int? realLastMsgTsExisting = row['realLastMessageTs'] as int?;
          if (realLastMsgTsExisting != null) {
            existing.updateLastMessage(
              lastMsgTextExisting ?? '',
              lastMsgPhotoExisting ?? '',
              DateTime.fromMillisecondsSinceEpoch(realLastMsgTsExisting),
            );
          } else {
            // ORDER FIX: no visible message — reconcile the sort key with the
            // conversation-row timestamp. Previously this branch never
            // updated anything, so a stale in-memory date survived every
            // reload and the sort kept disagreeing with fresh DB state.
            existing.updateLastMessageDate(
              DateTime.fromMillisecondsSinceEpoch(
                row['lastMessageDate'] as int? ?? 0,
              ),
            );
          }
          continue;
        }

        final modelId = row['modelId'] as String? ?? '';

        // Extract last message data from the joined query
        final String? lastMsgText = row['lastMessageText'] as String?;
        final String? lastMsgPhoto = row['lastMessagePhoto'] as String?;
        final int? realLastMsgTs = row['realLastMessageTs'] as int?;

        final manager = ConversationManager(
          conversationID: convID,
          conversationTitle: row['title'] as String? ?? 'Untitled',
          initialModelId: modelId,
          persistedModelTitle: row['modelTitle'] as String?,
          persistedModelImagePath: row['modelImagePath'] as String?,
          isStarred: (row['isStarred'] as int? ?? 0) == 1,
          starredDate:
              row['starredDate'] != null && (row['starredDate'] as int) > 0
              ? DateTime.fromMillisecondsSinceEpoch(row['starredDate'] as int)
              : null,
          lastMessageDate: realLastMsgTs != null
              ? DateTime.fromMillisecondsSinceEpoch(realLastMsgTs)
              : DateTime.fromMillisecondsSinceEpoch(
                  row['lastMessageDate'] as int? ?? 0,
                ),
          langCode: langCode,
          modelService: _modelService,
        );

        // Pre-populate the manager with the last message snippet so it doesn't have to fetch it
        if (lastMsgText != null || lastMsgPhoto != null) {
          manager.updateLastMessage(
            lastMsgText ?? '',
            lastMsgPhoto ?? '',
            DateTime.fromMillisecondsSinceEpoch(realLastMsgTs ?? 0),
          );
        }

        _conversationManagers[convID] = manager;

        // PERF FIX: Collect snapshot updates instead of awaiting each one (N+1 → batch)
        final persistedTitle = (row['modelTitle'] as String?)?.trim() ?? '';
        final persistedImage = (row['modelImagePath'] as String?)?.trim() ?? '';
        if (persistedTitle.isEmpty || persistedImage.isEmpty) {
          pendingSnapshotUpdates.add(
            _SnapshotUpdate(
              convID: convID,
              modelTitle: manager.modelTitle,
              modelImagePath: manager.modelImagePath,
            ),
          );
        }
      }

      // Remove managers for conversations that no longer exist in DB
      final staleIds = _conversationManagers.keys
          .where((id) => !freshIds.contains(id))
          .toList();
      for (final staleId in staleIds) {
        _conversationManagers[staleId]?.dispose();
        _conversationManagers.remove(staleId);
      }

      _allConversationIDs = freshIds.toList();

      _sortConversations();

      // PERF FIX: Fire-and-forget snapshot updates in background (non-blocking)
      if (pendingSnapshotUpdates.isNotEmpty) {
        Future.microtask(() async {
          for (final update in pendingSnapshotUpdates) {
            await ChatStorageService.updateConversationModelSnapshot(
              update.convID,
              modelTitle: update.modelTitle,
              modelImagePath: update.modelImagePath,
            );
          }
        });
      }
    } catch (e) {
      debugPrint("Error loading conversations: $e");
    } finally {
      _isLoading = false;
      _publishChanges();
      _updateConversationCache();
    }
  }

  Future<void> _conversationsDeleteConversation(String conversationID) async {
    final manager = _conversationManagers[conversationID];
    if (manager == null) return;

    // 1. PROTECTION CHECK: Active conversation check
    final BuildContext? context = mainScreenKey.currentContext;
    if (context != null) {
      final activeId = Provider.of<ConversationProvider>(
        context,
        listen: false,
      ).conversationID;

      if (activeId == conversationID) {
        debugPrint(
          "[InboxViewModel] Active conversation deleted. Triggering reset.",
        );
        mainScreenKey.currentState?.startNewConversation(closeSidebar: false);
      }
    }

    // 2. Remove from internal lists IMMEDIATELY (Animation handled by Tile)
    _allConversationIDs.remove(conversationID);
    _filteredConversationIDs.remove(conversationID);

    // Mark as deleted so AnimatedList doesn't double-animate
    manager.setDeleted(true);

    // Notify to update UI
    _publishChanges();

    // 3. Give UI a moment to animate before deleting from memory and DB
    Future.delayed(const Duration(milliseconds: 350), () async {
      _conversationManagers.remove(conversationID);
      manager.dispose();

      // 3a. Clean up media files from disk (fire-and-forget)
      final deleted = await ChatStorageService.deleteConversation(conversationID);
      final host = mainScreenKey.currentContext;
      if (host != null && host.mounted) {
        final l=AppLocalizations.of(host)!;
        _notificationService.showNotification(
          message: deleted ? l.conversationDeleted : l.requestFailed,
          type: deleted ? NotificationType.success : NotificationType.error,
        );
      }
      _updateConversationCache();

      // FIX: Refresh Arts gallery to remove media from deleted conversation
      try {
        final ctx = mainScreenKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Provider.of<ArtsProvider>(ctx, listen: false).refresh();
        }
      } catch (e) {
        debugPrint('[InboxViewModel] Arts refresh after delete failed: $e');
      }
    });
  }

  /// Deletes all generated media files associated with a conversation from disk.
  void _cleanupMediaFiles(String conversationID) {
    Future.microtask(() async {
      try {
        final paths = await ChatStorageService.getMediaPathsForConversation(
          conversationID,
        );
        for (final path in paths) {
          _deleteMediaPath(path);
        }
      } catch (e) {
        debugPrint('[InboxViewModel] Media cleanup error: $e');
      }
    });
  }

  /// Parses a media path (could be JSON array or single path) and deletes files.
  void _deleteMediaPath(String raw) {
    List<String> filePaths;
    try {
      final decoded = _tryJsonDecode(raw);
      if (decoded is List) {
        filePaths = decoded.cast<String>();
      } else {
        filePaths = [raw];
      }
    } catch (_) {
      filePaths = [raw];
    }

    for (final filePath in filePaths) {
      if (filePath.isEmpty) continue;
      if (filePath.startsWith('http://') || filePath.startsWith('https://')) {
        continue;
      }
      try {
        final file = File(filePath);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (e) {
        debugPrint('[InboxViewModel] Failed to delete file $filePath: $e');
      }
    }
  }
}
