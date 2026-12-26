part of '../storage.dart';

  Future<List<Map<String, String>>> _searchFindRelevantPastTurns({
    required String query,
    required String currentConversationId,
    int limit = 2,
  }) async {
    final uid = ChatStorageService._currentOwnerUid;
    final tokenizer = RagTokenizer();
    final terms = tokenizer.tokenize(query).toSet().take(8).toList();
    if (uid == null || terms.isEmpty || limit <= 0) return const [];

    try {
      final db = await DbHelper().db;
      final rows = await db.rawQuery(
        '''
        SELECT m.text, m.ts, c.title,
          COALESCE(a.text, '') AS answer
        FROM messages m
        JOIN conversations c ON c.id = m.conversationId
        LEFT JOIN messages a
          ON a.conversationId = m.conversationId
          AND a.idx = m.idx + 1 AND a.isUser = 0
          AND a.includeInContext = 1
        WHERE c.ownerUid = ? AND m.conversationId != ?
          AND m.isUser = 1 AND m.includeInContext = 1
          AND m.text IS NOT NULL AND length(trim(m.text)) > 0
        ORDER BY m.ts DESC
        LIMIT 250
        ''',
        [uid, currentConversationId],
      );

      final ranked = <({Map<String, dynamic> row, int hits})>[];
      for (final row in rows) {
        final text = (row['text'] as String?) ?? '';
        final messageTerms = tokenizer.tokenize(text).toSet();
        final hits = terms.where(messageTerms.contains).length;
        if (hits > 0) ranked.add((row: row, hits: hits));
      }
      ranked.sort((a, b) {
        final byHits = b.hits.compareTo(a.hits);
        if (byHits != 0) return byHits;
        return ((b.row['ts'] as int?) ?? 0).compareTo(
          (a.row['ts'] as int?) ?? 0,
        );
      });

      return ranked.take(limit).map((match) {
        final row = match.row;
        return {
          'title': (row['title'] as String?)?.trim().isNotEmpty == true
              ? (row['title'] as String).trim()
              : 'Earlier chat',
          'user': (row['text'] as String).trim(),
          'assistant': (row['answer'] as String? ?? '').trim(),
        };
      }).toList();
    } catch (error) {
      debugPrint('[Storage] Past-chat recall skipped');
      return const [];
    }
  }

Future<List<String>> _searchSearchConversations({
  required String query,
}) async {
  if (query.trim().isEmpty) {
    return [];
  }

  try {
    final db = await DbHelper().db;
    final results = await db.rawQuery(
      'SELECT DISTINCT conversationId FROM messages WHERE text LIKE ?',
      ['%$query%'],
    );

    return results.map((row) => row['conversationId'] as String).toList();
  } catch (e) {
    debugPrint("[Storage] Error searching conversations");
    return [];
  }
}

  // SQLite lower() only folds ASCII. Fold Turkish capitals on both
  // sides before the literal substring comparison, including dotted I.
  String _searchFold(String field) {
    for (final pair in const ['İi', 'Üü', 'Öö', 'Ğğ', 'Şş', 'Çç', 'ıi']) {
      field = "replace($field, '${pair[0]}', '${pair[1]}')";
    }
    return 'lower($field)';
  }

  Future<List<SearchHit>> _searchSearchMessagesDeep(String query) async {
    if (query.trim().isEmpty) {
      return [];
    }

    try {
      final db = await DbHelper().db;
      if (query.trim().length < 2) return [];
      final owner = ChatStorageService._currentOwnerUid;

      final results = await db.rawQuery(
        '''
        SELECT 
          m.conversationId, 
          m.text AS snippet, 
          m.ts AS timestamp, 
          c.title 
        FROM messages m 
        JOIN conversations c ON m.conversationId = c.id 
        WHERE c.ownerUid IS ? AND m.text IS NOT NULL AND m.text != ''
          AND instr(${_searchFold('m.text')}, ${_searchFold('?')}) > 0
        ORDER BY m.ts DESC 
        LIMIT 50
      ''',
        [owner, query.trim()],
      );
      if (owner != ChatStorageService._currentOwnerUid) return [];

      return results.map((row) {
        return SearchHit(
          conversationId: row['conversationId'] as String,
          title: (row['title'] as String?) ?? 'Sohbet',
          snippet: row['snippet'] as String,
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            row['timestamp'] as int? ?? 0,
          ),
          query: query,
        );
      }).toList();
    } catch (e) {
      debugPrint("[Storage] Error deep searching messages");
      return [];
    }
  }

  Future<List<Map<String, dynamic>>>
  _searchGetConversationsWithLastMessage() async {
    try {
      final db = await DbHelper().db;
      // We use a LEFT JOIN on the last message for each conversation.
      // Since 'conversations' table has 'lastMessageDate', we usually just need the snippet.
      // However, to be perfectly accurate with the 'lastMsg' logic usually used:
      final results = await db.rawQuery('''
        SELECT 
          c.id, 
          c.title, 
          c.modelId, 
          c.modelTitle,
          c.modelImagePath,
          c.isStarred, 
          c.starredDate, 
          c.lastMessageDate,
          m.text as lastMessageText,
          m.photoPath as lastMessagePhoto,
          CASE WHEN m.ts IS NULL THEN NULL
               ELSE MAX(m.ts, COALESCE(c.lastMessageDate, 0))
          END AS realLastMessageTs
        FROM conversations c
        LEFT JOIN messages m ON m.conversationId = c.id AND m.idx = (
            SELECT idx FROM messages 
            WHERE conversationId = c.id 
              AND ((text IS NOT NULL AND length(text) > 0) OR (photoPath IS NOT NULL AND length(photoPath) > 0))
            ORDER BY idx DESC LIMIT 1
        )
        -- Preserve completion time even when a streamed message began earlier.
        -- The Dart inbox sorts by (last visible activity,
        -- else conversations.lastMessageDate, else 0) — see
        -- compareConversationManagers. The SQL must feed rows in that same
        -- order, or the (unstable) Dart sort receives a differently-ordered
        -- input on every reload and tie groups permute "randomly".
        -- conversations.lastMessageDate defaults to 0 (schema + migration),
        -- so message-less legacy rows all tie at 0: break ties by id for a
        -- fully deterministic result order.
        ORDER BY COALESCE(realLastMessageTs, c.lastMessageDate, 0) DESC, c.id ASC
      ''');
      return results;
    } catch (e) {
      debugPrint("[Storage] Error fetching optimized conversations");
      return [];
    }
  }

Future<void> _searchAddRecentModel(
  String modelId, {
  required String langCode,
  required ModelService modelService,
}) async {
  // Virtual cortex models and dynamic don't have entries in the cached model list.
  // Resolve them to their known IDs for storage.
  String resolvedId = modelId;
  if (modelId == 'cortex/auto' || modelId == 'dynamic') {
    resolvedId = 'cortex/auto';
  } else if (modelId == 'cortex/roleplay') {
    resolvedId = 'cortex/roleplay';
  } else {
    final String modelSeriesId = modelService.getBaseIdFromFullId(
      modelId,
      langCode: langCode,
    );
    if (modelSeriesId.isNotEmpty) {
      resolvedId = modelSeriesId;
    }
  }

  final allModels = modelService.getCachedModelsSync();
  final bool isValidSeriesId =
      allModels.any((m) => m.id == resolvedId) ||
      resolvedId == 'cortex/auto' ||
      resolvedId == 'cortex/roleplay' ||
      resolvedId == 'dynamic';

  if (resolvedId.isEmpty || !isValidSeriesId) {
    debugPrint(
      "[Storage] FAILED to add recent model. Could not resolve a valid series ID from '$modelId'.",
    );
    return;
  }

  try {
    final db = await DbHelper().db;
    await db.insert('recent_models', {
      'model_id': resolvedId,
      'last_used': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    CacheService.invalidate(CacheKey.recentModels);
    debugPrint("[Storage] Added/Updated '$resolvedId' in recent models.");
  } catch (e) {
    _handleDiskError(e, 'addRecentModel');
  }
}

Future<List<String>> _searchGetRecentModelSeriesIds({
  required String langCode,
  required ModelService modelService,
}) async {
  final db = await DbHelper().db;
  final List<Map<String, dynamic>> rows = await db.query(
    'recent_models',
    columns: ['model_id'],
    orderBy: 'last_used DESC',
    limit: 10,
  );

  if (rows.isEmpty) return [];

  List<ModelEntity> allAvailableModels = modelService.getCachedModelsSync();
  if (allAvailableModels.isEmpty) {
    debugPrint(
      "[Storage] Master model cache is empty. Awaiting initial load...",
    );
    final loadedModels = await modelService.getModels(langCode: langCode);
    allAvailableModels = loadedModels ?? [];
  }

  final recentSeriesIds = <String>{};
  final availableSeriesIds = allAvailableModels.map((m) => m.id).toSet();

  for (final row in rows) {
    final modelIdFromDb = row['model_id'] as String?;
    if (modelIdFromDb == null) continue;

    if (availableSeriesIds.contains(modelIdFromDb)) {
      recentSeriesIds.add(modelIdFromDb);
    } else {
      debugPrint(
        "[Storage] Ignoring recent model '$modelIdFromDb' because it no longer exists.",
      );
    }
    if (recentSeriesIds.length >= 3) break;
  }

  return recentSeriesIds.toList();
}
