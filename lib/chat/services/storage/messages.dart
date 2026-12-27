part of '../storage.dart';

Future<void> _updateConversationTimestamp(
  String convId,
  Database db,
) async {
  if (ChatStorageService.isFluxMode || isFluxId(convId)) return;
  try {
    await db.update(
      'conversations',
      {'lastMessageDate': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [convId],
    );
  } catch (e) {
    _handleDiskError(e, '_updateConversationTimestamp');
  }
}

Future<void> _messagesUpdateConversationModelId(
  String id,
  String newModelId, {
  String? modelTitle,
  String? modelImagePath,
}) async {
  if (ChatStorageService.isFluxMode || isFluxId(id)) return;
  try {
    final db = await DbHelper().db;
    final updateData = <String, Object?>{'modelId': newModelId};
    if (modelTitle != null) {
      updateData['modelTitle'] = modelTitle;
    }
    if (modelImagePath != null) {
      updateData['modelImagePath'] = modelImagePath;
    }

    await db.update(
      'conversations',
      updateData,
      where: 'id = ?',
      whereArgs: [id],
    );
  } catch (e) {
    _handleDiskError(e, 'updateConversationModelId');
  }
}

Future<void> _messagesUpdateConversationModelSnapshot(
  String id, {
  required String modelTitle,
  required String modelImagePath,
}) async {
  if (ChatStorageService.isFluxMode || isFluxId(id)) return;
  try {
    final db = await DbHelper().db;
    await db.update(
      'conversations',
      {'modelTitle': modelTitle, 'modelImagePath': modelImagePath},
      where: 'id = ?',
      whereArgs: [id],
    );
  } catch (e) {
    _handleDiskError(e, 'updateConversationModelSnapshot');
  }
}

Future<void> _messagesUpdateStoredMessage(
  String convId,
  Message m,
  int idx,
) async {
  if (ChatStorageService.isFluxMode || isFluxId(convId) || !m.isVisible) return;
  try {
    final db = await DbHelper().db;

    // LOGIC UPDATE: Serialize attachment paths
    String? serializedAttachments;
    if (m.attachmentPaths.isNotEmpty) {
      serializedAttachments = jsonEncode(MediaVault.paths(m.attachmentPaths));
    }

    await db.update(
      'messages',
      {
        'uuid': m.id,
        'text': m.text,
        'isUser': m.isUserMessage ? 1 : 0,
        'isReported': m.isReported ? 1 : 0,
        // Store the JSON string in the existing column
        'photoPath': serializedAttachments,
        'model': m.model,
        'includeInContext': m.includeInContext ? 1 : 0,
        'ts': m.sentAt ?? DateTime.now().millisecondsSinceEpoch,
        'toolSteps': m.toolSteps.isNotEmpty ? jsonEncode(m.toolSteps) : null,
        'isIncomplete': m.isIncomplete ? 1 : 0,
        'isError': m.isError ? 1 : 0,
        'errorCode': m.errorCode,
        'inputMode': m.inputMode,
        'retryPlugins': m.retryPlugins,
        'flowParticipant': m.flowParticipant,
      },
      where: 'conversationId = ? AND idx = ?',
      whereArgs: [convId, idx],
    );
    await _updateConversationTimestamp(convId, db);
  } catch (e) {
    _handleDiskError(e, 'updateStoredMessage');
  }
}

void _queueVisibleMessages(Batch batch, String convId, List<Message> visibleMsgs) {
    for (int i = 0; i < visibleMsgs.length; i++) {
      final m = visibleMsgs[i];

      // LOGIC UPDATE: Serialize attachment paths
      String? serializedAttachments;
      if (m.attachmentPaths.isNotEmpty) {
        serializedAttachments = jsonEncode(MediaVault.paths(m.attachmentPaths));
      }

      batch.insert('messages', {
        'uuid': m.id,
        'conversationId': convId,
        'idx': i,
        'isUser': m.isUserMessage ? 1 : 0,
        'text': m.text,
        'photoPath': serializedAttachments, // Store JSON here
        'webSearchSources': m.webSearchSources != null
            ? jsonEncode(m.webSearchSources)
            : null,
        'isReported': m.isReported ? 1 : 0,
        'model': m.model,
        'includeInContext': m.includeInContext ? 1 : 0,
        'ts': m.sentAt ?? DateTime.now().millisecondsSinceEpoch,
        'toolSteps': m.toolSteps.isNotEmpty ? jsonEncode(m.toolSteps) : null,
        'isIncomplete': m.isIncomplete ? 1 : 0,
        'isError': m.isError ? 1 : 0,
        'errorCode': m.errorCode,
        'inputMode': m.inputMode,
        'retryPlugins': m.retryPlugins,
        'flowParticipant': m.flowParticipant,
      });
    }
}

Future<void> _messagesSaveCurrentMessages(
  String convId,
  List<Message> msgs,
) async {
  if (ChatStorageService.isFluxMode || isFluxId(convId)) return;
  // Filter out invisible messages from the batch save
  final visibleMsgs = msgs.where((m) => m.isVisible).toList();

  try {
    final db = await DbHelper().db;
    final batch = db.batch();
    batch.delete(
      'messages',
      where: 'conversationId = ?',
      whereArgs: [convId],
    );

    _queueVisibleMessages(batch, convId, visibleMsgs);
    await batch.commit(noResult: true);

    if (msgs.isNotEmpty) {
      await _updateConversationTimestamp(convId, db);
      final lastMessage = msgs.last;

      // Helper to get a displayable path for the stream (usually just the first one or null)
      final displayPath = lastMessage.attachmentPaths.isNotEmpty
          ? lastMessage.attachmentPaths.first
          : null;

      ChatStorageService._lastMsgController.add({
        'convId': convId,
        'text': lastMessage.text,
        'photoPath': displayPath,
        // Stream listeners might expect a single path or null
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
    }
  } catch (e) {
    _handleDiskError(e, 'saveCurrentMessages');
  }
}

Future<Map<String, dynamic>?> _messagesGetLastMessage(
  String conversationID,
) async {
  final db = await DbHelper().db;
  final rows = await db.query(
    'messages',
    where: 'conversationId = ? AND ((text IS NOT NULL AND length(text) > 0) OR (photoPath IS NOT NULL AND length(photoPath) > 0))',
    whereArgs: [conversationID],
    orderBy: 'idx DESC',
    limit: 1,
  );
  return rows.isNotEmpty ? rows.first : null;
}

Future<List<Message>> _messagesRemoveEmptyMessagesForConversation(
  String convId,
  List<Message> inMemory,
) async {
  try {
    final db = await DbHelper().db;
    await db.delete(
      'messages',
      where: 'conversationId = ? AND (text IS NULL OR length(text) = 0) AND (photoPath IS NULL OR length(photoPath)=0)',
      whereArgs: [convId],
    );
  } catch (e) {
    _handleDiskError(e, 'removeEmptyMessagesForConversation');
  }

  // Logic Update: Check hasAttachments
  return inMemory
      .where((m) => m.text.trim().isNotEmpty || m.hasAttachments)
      .toList();
}

Future<Map<String, dynamic>?> _messagesGetMessageByIdx(
  String convId,
  int idx,
) async {
  final db = await DbHelper().db;
  final rows = await db.query(
    'messages',
    where: 'conversationId = ? AND idx = ?',
    whereArgs: [convId, idx],
    limit: 1,
  );
  return rows.isNotEmpty ? rows.first : null;
}

Future<Message?> _messagesGetMessageAtIndex(String convId, int idx) async {
  final row = await ChatStorageService.getMessageByIdx(convId, idx);
  if (row == null) return null;
  final message = Message.fromMap(row);
  if (!MediaVault.enabled || message.attachmentPaths.isEmpty) return message;
  final paths = await Future.wait(message.attachmentPaths.map(MediaVault.display));
  return message.copyWith(attachmentPaths: paths.whereType<String>().toList());
}

Future<void> _messagesUpsertMessage(String convId, int idx, Message m) async {
  if (ChatStorageService.isFluxMode || isFluxId(convId) || !m.isVisible) return;
  try {
    final db = await DbHelper().db;

    String? serializedAttachments;
    if (m.attachmentPaths.isNotEmpty) {
      serializedAttachments = jsonEncode(MediaVault.paths(m.attachmentPaths));
    }

    final messageData = {
      'uuid': m.id,
      'conversationId': convId,
      'idx': idx,
      'isUser': m.isUserMessage ? 1 : 0,
      'text': m.text,
      'photoPath': serializedAttachments,
      'webSearchSources': m.webSearchSources != null
          ? jsonEncode(m.webSearchSources)
          : null,
      'isReported': m.isReported ? 1 : 0,
      'model': m.model,
      'includeInContext': m.includeInContext ? 1 : 0,
      'ts': m.sentAt ?? DateTime.now().millisecondsSinceEpoch,
      'toolSteps': m.toolSteps.isNotEmpty ? jsonEncode(m.toolSteps) : null,
      'isIncomplete': m.isIncomplete ? 1 : 0,
      'isError': m.isError ? 1 : 0,
      'errorCode': m.errorCode,
      'inputMode': m.inputMode,
        'retryPlugins': m.retryPlugins,
      'flowParticipant': m.flowParticipant,
    };

    await db.insert(
      'messages',
      messageData,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await _updateConversationTimestamp(convId, db);
    final now = DateTime.now().millisecondsSinceEpoch;

    final displayPath = m.attachmentPaths.isNotEmpty
        ? m.attachmentPaths.first
        : null;

    ChatStorageService._lastMsgController.add({
      'convId': convId,
      'text': m.text,
      'photoPath': displayPath,
      'ts': now,
    });
  } catch (e) {
    _handleDiskError(e, 'upsertMessage');
  }
}
