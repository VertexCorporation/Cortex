import 'package:cortex/chat/flux.dart';
// lib/chat/services/storage.dart

import 'package:cortex/security/media_vault.dart';
import 'dart:async';
import 'dart:convert';

import 'package:cortex/cache.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/rag/retrieval.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../library/backend/data/entity.dart';
import '../../library/backend/data/service.dart';
import 'database.dart';
import '../messages/messages.dart';

import 'package:cortex/axon/inbox/logic/search_hit.dart';

part 'storage/search.dart';
part 'storage/messages.dart';
part 'storage/cleanup.dart';

class ChatStorageService {
  /* ---------- conversation ---------- */

  static String? get _currentOwnerUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      // Local chat persistence must keep working during startup and in
      // environments where Firebase Auth has not been initialized yet.
      return null;
    }
  }

  static final _titleController =
      StreamController<Map<String, String>>.broadcast();

  static Stream<Map<String, String>> get titleStream => _titleController.stream;

  static final _lastMsgController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get lastMsgStream =>
      _lastMsgController.stream;

  static final _conversationResetController =
      StreamController<void>.broadcast();

  static Stream<void> get conversationResetStream =>
      _conversationResetController.stream;

  static final _externalChangeController =
      StreamController<Set<String>>.broadcast();

  /// Conversations changed outside the normal UI write path (cloud sync,
  /// account switch). Listeners should reload from the database.
  static Stream<Set<String>> get externalChangeStream =>
      _externalChangeController.stream;

  /// Called by the sync layer after it wrote to the database. With
  /// [clearFirst] (account switch) the inbox is emptied before reloading so
  /// nothing from the previous account stays on screen.
  static void notifyExternalChange(
    Set<String> conversationIds, {
    bool clearFirst = false,
  }) {
    CacheService.invalidateConversationCache();
    CacheService.invalidate(CacheKey.recentModels);
    AppDataState().markUserDataAsChanged();
    if (clearFirst) _conversationResetController.add(null);
    _externalChangeController.add(conversationIds);
  }

  static bool isFluxMode = false;

  // A stable review id makes concurrent resume and tap delivery idempotent.
  static Future<bool> insertReview(String owner, String id, String title, String body) async {
    final db = await DbHelper().db;
    void guard() {
      if (_currentOwnerUid != owner || DbHelper().accountId != owner) {
        throw StateError('Review owner changed');
      }
    }
    final created = await db.transaction((txn) async {
      guard();
      final found = await txn.query('conversations', columns: ['id'],
          where: 'id = ?', whereArgs: [id], limit: 1);
      if (found.isNotEmpty) return false;
      final batch = txn.batch();
      batch.insert('conversations', {
        'id': id, 'ownerUid': owner, 'title': title, 'modelId': 'cortex/auto',
        'modelTitle': 'Cortex', 'modelImagePath': '',
        'lastMessageDate': DateTime.now().millisecondsSinceEpoch,
      });
      _queueVisibleMessages(batch, id, [
        Message(text: body, isUserMessage: false, isThinking: false, model: 'cortex/auto'),
      ]);
      await batch.commit(noResult: true);
      guard();
      return true;
    });
    if (created) {
      CacheService.invalidateConversationCache();
      AppDataState().markUserDataAsChanged();
    }
    return created;
  }

  /// Explicit promotion only. Persist a new identity and all visible rows in
  /// one transaction. Late writes to the old flux: identity stay blocked.
  static Future<void> saveFluxSnapshot({
    required String source,
    required String id,
    required String title,
    required List<Message> messages,
    required String? modelId,
    required String? modelTitle,
    required String? modelImagePath,
    required bool Function() stillCurrent,
  }) async {
    final owner = _currentOwnerUid;
    final rows = messages.where((m) => m.isVisible).toList();
    if (!isFluxId(source) || isFluxId(id) || rows.isEmpty) {
      throw StateError('Invalid Flux snapshot');
    }
    final db = await DbHelper().db;
    await db.transaction((txn) async {
      void check() {
        if (!stillCurrent() || owner != _currentOwnerUid ||
            DbHelper().accountId != owner) {
          throw StateError('Flux session changed');
        }
      }
      check();
      final batch = txn.batch();
      batch.insert('conversations', {
        'id': id,
        'ownerUid': owner,
        'title': title,
        'modelId': modelId,
        'modelTitle': modelTitle ?? '',
        'modelImagePath': modelImagePath ?? '',
        'lastMessageDate': DateTime.now().millisecondsSinceEpoch,
      });
      _queueVisibleMessages(batch, id, rows);
      await batch.commit(noResult: true);
      check();
    });
    AppDataState().markUserDataAsChanged();
  }

  static Future<String?> saveConversation(
    String id,
    String title,
    List<dynamic> _, {
    String? modelId,
    String? modelTitle,
    String? modelImagePath,
    bool isStarred = false,
  }) async {
    if (isFluxMode || isFluxId(id)) return null;
    try {
      final db = await DbHelper().db;
      final savedTitle = await db.transaction((txn) async {
        final existing = await txn.query(
          'conversations',
          columns: ['title'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (existing.isNotEmpty) return existing.first['title'] as String?;

        // Conversation IDs are unique. Display names may be shared.
        final displayTitle = title.trim().isEmpty ? 'New Chat' : title.trim();
        await txn.insert('conversations', {
          'id': id,
          'ownerUid': _currentOwnerUid,
          'title': displayTitle,
          'modelId': modelId,
          'modelTitle': modelTitle ?? '',
          'modelImagePath': modelImagePath ?? '',
          'isStarred': isStarred ? 1 : 0,
          'lastMessageDate': DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        return displayTitle;
      });

      AppDataState().markUserDataAsChanged();
      return savedTitle;
    } catch (e) {
      _handleDiskError(e, 'saveConversation');
      return null;
    }
  }

  /// Returns a small set of relevant turns from this Firebase user's earlier
  /// chats. Older records without an owner are intentionally skipped so a
  /// shared device never exposes one account's history to another.
  static Future<List<Map<String, String>>> findRelevantPastTurns({
    required String query,
    required String currentConversationId,
    int limit = 2,
  }) => _searchFindRelevantPastTurns(
    query: query,
    currentConversationId: currentConversationId,
    limit: limit,
  );

  // --- FEATURE: Deep Search ---
  /// Searches for conversations containing messages matching the query.
  /// Returns a list of conversation IDs.
  static Future<List<String>> searchConversations({
    required String query,
  }) => _searchSearchConversations(query: query);

  /// Deep search for messages that match the query
  static Future<List<SearchHit>> searchMessagesDeep(String query) =>
      _searchSearchMessagesDeep(query);

  /// Optimized fetch: Gets all conversations joined with their last message details.
  /// Replaces the N+1 loop in InboxViewModel.
  static Future<List<Map<String, dynamic>>>
  getConversationsWithLastMessage() => _searchGetConversationsWithLastMessage();

  static Future<void> addRecentModel(
    String modelId, {
    required String langCode,
    required ModelService modelService,
  }) => _searchAddRecentModel(
    modelId,
    langCode: langCode,
    modelService: modelService,
  );

  static Future<List<String>> getRecentModelSeriesIds({
    required String langCode,
    required ModelService modelService,
  }) => _searchGetRecentModelSeriesIds(
    langCode: langCode,
    modelService: modelService,
  );

  static Future<void> updateConversationModelId(
    String id,
    String newModelId, {
    String? modelTitle,
    String? modelImagePath,
  }) => _messagesUpdateConversationModelId(
    id,
    newModelId,
    modelTitle: modelTitle,
    modelImagePath: modelImagePath,
  );

  static Future<void> updateConversationModelSnapshot(
    String id, {
    required String modelTitle,
    required String modelImagePath,
  }) => _messagesUpdateConversationModelSnapshot(
    id,
    modelTitle: modelTitle,
    modelImagePath: modelImagePath,
  );

  /* ---------- messages (append / update) ---------- */

  static Future<void> updateStoredMessage(
    String convId,
    Message m,
    int idx,
  ) => _messagesUpdateStoredMessage(convId, m, idx);

  static Future<void> saveCurrentMessages(
    String convId,
    List<Message> msgs,
  ) => _messagesSaveCurrentMessages(convId, msgs);

  /* ---------- helpers ---------- */

  static Future<Map<String, dynamic>?> getLastMessage(
    String conversationID,
  ) => _messagesGetLastMessage(conversationID);

  static Future<List<Message>> removeEmptyMessagesForConversation(
    String convId,
    List<Message> inMemory,
  ) => _messagesRemoveEmptyMessagesForConversation(convId, inMemory);

  static Future<Map<String, dynamic>?> getMessageByIdx(
    String convId,
    int idx,
  ) => _messagesGetMessageByIdx(convId, idx);

  /// Retrieves a Message object at a specific index for a conversation.
  /// Returns null if no message exists at that index.
  static Future<Message?> getMessageAtIndex(String convId, int idx) =>
      _messagesGetMessageAtIndex(convId, idx);

  static Future<void> upsertMessage(String convId, int idx, Message m) =>
      _messagesUpsertMessage(convId, idx, m);

  /// Returns all media attachment paths from all conversations.
  /// Used by the Arts gallery to display user-created content.
  static Future<List<Map<String, dynamic>>> getAllGeneratedMedia() async {
    try {
      final db = await DbHelper().db;
      // JOIN with conversations to get the modelId for each media item.
      // This allows the Arts screen to route to the correct model on edit.
      final rows = await db.rawQuery('''
        SELECT m.photoPath, m.conversationId, c.modelId
        FROM messages m
        LEFT JOIN conversations c ON c.id = m.conversationId
        WHERE m.photoPath IS NOT NULL AND length(m.photoPath) > 0 AND m.isUser = 0
        ORDER BY m.ts DESC, m.id DESC
      ''');
      return rows;
    } catch (e) {
      debugPrint("[ChatStorage] Error fetching all generated media");
      return [];
    }
  }

  /// Returns all media attachment paths for a specific conversation.
  /// Used to clean up files from disk when a conversation is deleted.
  static Future<List<String>> getMediaPathsForConversation(
    String convId,
  ) async {
    try {
      final db = await DbHelper().db;
      final rows = await db.query(
        'messages',
        columns: ['photoPath'],
        where: 'conversationId = ? AND photoPath IS NOT NULL AND length(photoPath) > 0',
        whereArgs: [convId],
      );
      return rows
          .map((r) => r['photoPath'] as String)
          .where((p) => p.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint(
        "[ChatStorage] Error fetching media paths for conversation: $e",
      );
      return [];
    }
  }

  static Future<bool> deleteConversation(String id) =>
      _cleanupDeleteConversation(id);

  static Future<void> deleteConversationsForModel(String modelId) =>
      _cleanupDeleteConversationsForModel(modelId);

  static Future<void> setStarred(String id, bool starred) =>
      _cleanupSetStarred(id, starred);

  static Future<String?> renameConversation(
    String id,
    String newTitle, {
    String source = 'unknown',
    String? expectedCurrentTitle,
  }) => _cleanupRenameConversation(
    id,
    newTitle,
    source: source,
    expectedCurrentTitle: expectedCurrentTitle,
  );

  /// Retrieves the title of a conversation by its ID.
  static Future<String?> getConversationTitle(String id) =>
      _cleanupGetConversationTitle(id);

  static Future<void> deleteAllConversations() =>
      _cleanupDeleteAllConversations();

  static Future<bool> hasAnyConversations() => _cleanupHasAnyConversations();

}
