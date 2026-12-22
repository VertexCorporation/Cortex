import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'actions.dart';

/// Android's launcher activity is exported. Never treat an action id or a
/// conversation id from an Intent as authorization to post a message.
class ChatReplies {
  static const category = 'cortex.chat';
  static const action = 'cortex.reply';
  static const _key = 'chat.reply.tickets';
  static const _ttl = Duration(days: 1);

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    final tickets =
        jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    final cutoff = DateTime.now().subtract(_ttl).millisecondsSinceEpoch;
    tickets.removeWhere((_, value) => value['created'] < cutoff);
    return tickets;
  }

  static Future<String> issue(String owner, String conversation) async {
    final prefs = await SharedPreferences.getInstance();
    final tickets = _read(prefs);
    final id = const Uuid().v4();
    tickets[id] = {
      'owner': owner,
      'chat': conversation,
      'created': DateTime.now().millisecondsSinceEpoch,
    };
    while (tickets.length > 32) {
      tickets.remove(tickets.keys.first);
    }
    await prefs.setString(_key, jsonEncode(tickets));
    return id;
  }

  static Future<ReplyAction?> redeem(
    Map<String, dynamic> payload,
    String? input,
    String? owner,
  ) async {
    final text = input?.trim() ?? '';
    if (text.isEmpty || owner == null || payload['type'] != 'background_chat') {
      return null;
    }
    final prefs = await SharedPreferences.getInstance();
    final tickets = _read(prefs);
    final ticket = tickets[payload['ticket']];
    if (ticket == null ||
        ticket['owner'] != owner ||
        ticket['chat'] != payload['conversation_id']) {
      return null;
    }
    tickets.remove(payload['ticket']);
    if (!await prefs.setString(_key, jsonEncode(tickets))) return null;
    return ReplyAction(text, ticket['chat'] as String, owner);
  }
}
