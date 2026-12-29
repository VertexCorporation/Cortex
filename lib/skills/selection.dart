import 'dart:convert';

import 'package:cortex/chat/flux.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'skills.dart';

/// Remembers which skill is on in each chat of the signed-in account.
///
/// Stored on this device only. The null key is the chat that has not been
/// created yet; it and temporary chats are never written to storage.
class SkillSelection {
  static const _limit = 200;
  final _byChat = <String?, Skill>{};
  String? _uid;
  Future<void> _restored = Future.value();

  static String _key(String uid) => 'skills_v1_$uid';

  Skill? of(String? chat) => _byChat[chat];

  /// Switches to [uid] and restores its chats. Choices made while the
  /// storage is being read win.
  Future<void> load(String uid) {
    if (_uid == uid) return _restored;
    if (_uid != null) _byChat.clear();
    _uid = uid;
    return _restored = _restore(uid);
  }

  Future<void> _restore(String uid) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key(uid));
      if (raw == null || _uid != uid) return;
      final saved = jsonDecode(raw);
      if (saved is! Map) return;
      final recent = Map.of(_byChat);
      _byChat.clear();
      for (final MapEntry(:key, :value) in saved.entries) {
        if (Skill.byName(value) case final skill?) _byChat['$key'] = skill;
      }
      _byChat.addAll(recent);
    } catch (e) {
      debugPrint('[Skills] Could not restore selections: $e');
    }
  }

  void select(String? chat, Skill? skill) {
    // Reinserting keeps the most recently changed chats at the end.
    _byChat.remove(chat);
    if (skill != null) _byChat[chat] = skill;
    if (chat != null) _save();
  }

  /// Moves the choice made before the first message to the new chat.
  void adopt(String chat) {
    final pending = _byChat.remove(null);
    if (pending != null) select(chat, pending);
  }

  void clear() {
    _byChat.clear();
    _uid = null;
  }

  Future<void> _save() async {
    final uid = _uid;
    if (uid == null) return;
    // Writing earlier would drop the chats that are still being read.
    await _restored;
    if (_uid != uid) return;
    final stored = [
      for (final MapEntry(:key, :value) in _byChat.entries)
        if (key != null && !isFluxId(key)) MapEntry(key, value.name),
    ];
    final data = jsonEncode(Map.fromEntries(
      stored.skip(stored.length > _limit ? stored.length - _limit : 0),
    ));
    try {
      await (await SharedPreferences.getInstance()).setString(_key(uid), data);
    } catch (e) {
      debugPrint('[Skills] Could not save selections: $e');
    }
  }
}
