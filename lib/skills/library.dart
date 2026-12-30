import 'dart:convert';

import 'package:cortex/chat/services/firewall.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'skills.dart';

/// Imported skills saved on this device for one account. Not synced.
class SkillLibrary {
  static const maxSkills = 20;

  String? _uid;
  List<Skill> _items = [];
  Future<void> _restored = Future.value();

  static String key(String uid) => 'skills_custom_v1_$uid';

  List<Skill> get items => List.unmodifiable(_items);

  /// Switches to [uid] and restores its imported skills.
  Future<void> load(String uid) {
    if (_uid == uid) return _restored;
    if (_uid != null) _items = [];
    _uid = uid;
    return _restored = _restore(uid);
  }

  Future<void> _restore(String uid) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key(uid));
      if (raw == null || _uid != uid) return;
      final saved = jsonDecode(raw);
      if (saved is! List) return;
      final parsed = <Skill>[];
      for (final entry in saved) {
        if (entry is! Map) continue;
        final skill = _fromJson(entry);
        if (skill != null) parsed.add(skill);
      }
      final recent = _items;
      _items = [
        ...parsed.where((skill) => !recent.any((s) => s.id == skill.id)),
        ...recent,
      ];
    } catch (e) {
      debugPrint('[Skills] Could not restore imported skills: $e');
    }
  }

  static Skill? _fromJson(Map entry) {
    final id = entry['id'];
    final title = entry['title'];
    final description = entry['description'];
    final instruction = entry['instruction'];
    final source = entry['source'];
    if (id is! String || !id.startsWith('gh_') || id.length > 40) return null;
    if (title is! String || instruction is! String) return null;
    final body = instruction.trim();
    if (body.isEmpty || body.length > skillMaxInstruction) return null;
    final prompt = Skill.wrap(body);
    if (PromptFirewall.sanitizeCustomInstruction(prompt) != prompt) return null;
    return Skill.imported(
      id: id,
      title: title.trim().isEmpty ? 'Skill' : title.trim(),
      description: description is String ? description.trim() : '',
      instruction: body,
      source: source is String ? source : '',
    );
  }

  Future<void> add(Skill skill) async {
    if (!skill.custom) return;
    final index = _items.indexWhere((s) => s.id == skill.id);
    if (index < 0 && _items.length >= maxSkills) {
      throw StateError('skill limit reached');
    }
    if (index < 0) {
      _items = [..._items, skill];
    } else {
      final next = [..._items];
      next[index] = skill;
      _items = next;
    }
    await _save();
  }

  Future<void> remove(String id) async {
    _items = _items.where((s) => s.id != id).toList();
    await _save();
  }

  void clear() {
    _uid = null;
    _items = [];
  }

  Future<void> _save() async {
    final uid = _uid;
    if (uid == null) return;
    // Writing earlier would drop the skills that are still being read.
    await _restored;
    if (_uid != uid) return;
    final data = jsonEncode([
      for (final skill in _items)
        {
          'id': skill.id,
          'title': skill.customTitle,
          'description': skill.customDescription,
          'instruction': skill.instruction,
          'source': skill.source,
        },
    ]);
    try {
      await (await SharedPreferences.getInstance()).setString(key(uid), data);
    } catch (e) {
      debugPrint('[Skills] Could not save imported skills: $e');
    }
  }
}
