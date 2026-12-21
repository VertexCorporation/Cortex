import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Only accept explicit memory exports, never entire conversation archives.
List<String> parseFacts(String raw) {
  final text = raw.trim();
  if (text.length > 1000000) throw const FormatException();
  if (!text.startsWith('{') && !text.startsWith('[')) {
    final lines = const LineSplitter().convert(text);
    if (lines.length > 2000) throw const FormatException();
    final bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+');
    return lines
        .where((line) => !line.trimLeft().startsWith('```'))
        .map((line) => line.replaceFirst(bullet, ''))
        .toList();
  }
  final data = jsonDecode(text);
  if (data is Map && data['version'] != null && data['version'] != 1) {
    throw const FormatException();
  }
  final list = data is Map ? data['memories'] ?? data['saved_memories'] : data;
  if (list is! List || list.length > 2000) throw const FormatException();
  return list.map<String>((entry) {
    final value = entry is Map
        ? entry['text'] ?? entry['memory'] ?? entry['content']
        : entry;
    if (value is! String) throw const FormatException();
    return value;
  }).toList();
}

class UserMemoryProvider extends ChangeNotifier {
  static const int memoryCharLimit = 2048;
  final _entries = <String>[];
  final _details = <String, Map<String, dynamic>>{};
  List<String> get memoryList => ready ? List.unmodifiable(_entries) : const [];
  String get memory => _entries.join('\n');
  bool get isMemoryLimitReached => memory.length >= memoryCharLimit;
  String _instruction = '';
  String get customInstruction => ready ? _instruction : '';
  bool _automatic = true, _past = false;
  bool get automatic => _automatic;
  bool get past => ready && _past;
  List<String> _profile = List.filled(4, '');
  List<String> get profile =>
      ready ? List.unmodifiable(_profile) : List.filled(4, '');
  Iterable<String> get profileHints sync* {
    const labels = ['Preferred name', 'Occupation', 'Interests', 'Goals'];
    for (final (i, value) in profile.indexed) {
      if (i < labels.length && value.isNotEmpty) yield '${labels[i]}: $value';
    }
  }

  Map<String, dynamic>? details(String text) => _details[text];
  String? _uid;
  int generation = 0;
  StreamSubscription<User?>? _listener;
  SharedPreferences? _prefs;
  bool get ready =>
      _prefs != null &&
      (_uid == 'device-only'
          ? Firebase.apps.isEmpty
          : FirebaseAuth.instance.currentUser?.uid == _uid);
  String get _key => 'cortex_memory_v2_$_uid';
  UserMemoryProvider() {
    if (Firebase.apps.isEmpty) {
      _load('device-only');
      return;
    }
    _listener = FirebaseAuth.instance.authStateChanges().listen(
      (u) => _load(u?.uid),
    );
  }
  @override
  void dispose() {
    generation++;
    _listener?.cancel();
    super.dispose();
  }

  Future<void> _load(String? uid) async {
    final ticket = ++generation;
    _prefs = null;
    _uid = uid;
    _entries.clear();
    _details.clear();
    _instruction = '';
    _automatic = true;
    _past = false;
    _profile = List.filled(4, '');
    notifyListeners();
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (ticket != generation) return;
    final raw = prefs.getString(_key);
    // Older unscoped data has no reliable owner. Only migrate a known owner.
    if (raw != null) {
      try {
        final d = jsonDecode(raw) as Map;
        _entries.addAll((d['entries'] as List).whereType<String>());
        _instruction = d['instruction'] as String;
        _automatic = d['automatic'] as bool;
        _past = d['past'] as bool;
        _profile = List<String>.from(d['profile']);
        for (final item in (d['details'] as Map).entries) {
          _details[item.key] = Map<String, dynamic>.from(item.value);
        }
      } catch (_) {
        return;
      }
    }
    _prefs = prefs;
    notifyListeners();
  }

  Future<void> _save() async {
    if (!ready) return;
    final write = _prefs!.setString(
      _key,
      jsonEncode({
        'entries': _entries,
        'instruction': _instruction,
        'automatic': automatic,
        'past': past,
        'profile': profile,
        'details': _details,
      }),
    );
    notifyListeners();
    if (!await write) throw StateError('Memory write failed');
  }

  Future<void> configure({
    bool? auto,
    bool? history,
    List<String>? values,
  }) async {
    if (!ready) return;
    _automatic = auto ?? automatic;
    _past = history ?? past;
    if (values != null) _profile = List.of(values);
    await _save();
  }

  Future<void> addMemory(
    String memory, {
    String source = 'manual',
    String? chat,
    String? platform,
  }) async {
    if (!ready || source == 'chat' && !automatic) return;
    final text = memory.trim();
    if (text.isEmpty ||
        _entries.contains(text) ||
        [..._entries, text].join('\n').length > memoryCharLimit) {
      return;
    }
    _entries.add(text);
    _details[text] = {
      'created': DateTime.now().toUtc().toIso8601String(),
      'source': source,
      'platform': ?platform,
      'chat': ?chat,
    };
    await _save();
  }

  Future<void> removeMemory(int i) async {
    if (!ready || i < 0 || i >= _entries.length) return;
    _details.remove(_entries.removeAt(i));
    await _save();
  }

  Future<void> editMemory(int i, String value) async {
    if (!ready || i < 0 || i >= _entries.length) return;
    final text = value.trim();
    if (text.isEmpty) return removeMemory(i);
    if (_entries.contains(text) ||
        memory.length - _entries[i].length + text.length > memoryCharLimit) {
      return;
    }
    _details[text] = {
      ...?_details.remove(_entries[i]),
      'updated': DateTime.now().toUtc().toIso8601String(),
    };
    _entries[i] = text;
    await _save();
  }

  Future<void> updateMemory(String value) async {
    if (!ready || value.length > memoryCharLimit) return;
    _entries
      ..clear()
      ..addAll(value.split('\n').where((s) => s.trim().isNotEmpty).toSet());
    _details.removeWhere((k, _) => !_entries.contains(k));
    await _save();
  }

  Future<void> clearMemory() async {
    if (!ready) return;
    _entries.clear();
    _details.clear();
    await _save();
  }

  Future<void> updateCustomInstruction(String value) async {
    if (!ready) return;
    _instruction = value;
    await _save();
  }
}
