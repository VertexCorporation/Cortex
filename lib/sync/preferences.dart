// lib/sync/preferences.dart
//
// Per-account sync settings and bookkeeping, stored in SharedPreferences.
// Keys are scoped by uid so one account's choices never leak into another's.

import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Position in a remote collection: the last document seen, ordered by the
/// server `updatedAt` timestamp and then by document id.
class SyncCursor {
  const SyncCursor(this.updatedAtMicros, this.docId);

  final int updatedAtMicros;
  final String docId;

  Map<String, Object> toJson() => {'t': updatedAtMicros, 'id': docId};

  static SyncCursor? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final t = raw['t'];
    final id = raw['id'];
    if (t is! num || id is! String) return null;
    return SyncCursor(t.toInt(), id);
  }
}

class SyncPreferences {
  SyncPreferences({
    required this.enabled,
    required this.wifiOnly,
    required this.syncChats,
    required this.syncMedia,
    required this.syncUnowned,
    required this.lastSuccessAt,
    required this.cursors,
    required this.knownWipeEpoch,
  });

  factory SyncPreferences.defaults() => SyncPreferences(
        enabled: false, // Cloud sync is opt-in.
        wifiOnly: true,
        syncChats: true,
        syncMedia: false,
        syncUnowned: false,
        lastSuccessAt: null,
        cursors: {},
        knownWipeEpoch: 0,
      );

  bool enabled;
  bool wifiOnly;
  bool syncChats;
  bool syncMedia;

  /// Whether chats with an unknown owner (`ownerUid` NULL) are uploaded. Asked
  /// every time the user turns sync on while such chats exist.
  bool syncUnowned;
  DateTime? lastSuccessAt;
  Map<String, SyncCursor> cursors;
  int knownWipeEpoch;

  /// Whether chat change capture should be running in SQLite.
  bool get captureActive => enabled && syncChats;

  static String _key(String uid) => 'cloud_sync_prefs_v1_$uid';
  static const String _deviceKey = 'cloud_sync_device_id_v1';

  static Future<SyncPreferences> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(uid));
    if (raw == null) return SyncPreferences.defaults();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final cursors = <String, SyncCursor>{};
      final rawCursors = map['cursors'];
      if (rawCursors is Map) {
        rawCursors.forEach((k, v) {
          final c = SyncCursor.fromJson(v);
          if (c != null) cursors[k.toString()] = c;
        });
      }
      final last = map['lastSuccessAt'];
      return SyncPreferences(
        enabled: map['enabled'] == true,
        wifiOnly: map['wifiOnly'] != false,
        syncChats: map['syncChats'] != false,
        syncMedia: map['syncMedia'] == true,
        // Sync that was on before this choice existed has already uploaded
        // these chats; keep them in sync until the user is asked.
        syncUnowned: (map['syncUnowned'] ?? map['enabled']) == true,
        lastSuccessAt:
            last is int ? DateTime.fromMillisecondsSinceEpoch(last) : null,
        cursors: cursors,
        knownWipeEpoch: (map['knownWipeEpoch'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return SyncPreferences.defaults();
    }
  }

  Future<void> save(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(uid),
      jsonEncode({
        'enabled': enabled,
        'wifiOnly': wifiOnly,
        'syncChats': syncChats,
        'syncMedia': syncMedia,
        'syncUnowned': syncUnowned,
        'lastSuccessAt': lastSuccessAt?.millisecondsSinceEpoch,
        'cursors': cursors.map((k, v) => MapEntry(k, v.toJson())),
        'knownWipeEpoch': knownWipeEpoch,
      }),
    );
  }

  /// A random id per installation; used to recognise this device's own
  /// writes when they come back in a delta pull.
  static Future<String> deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final rnd = Random.secure();
    final id = List.generate(16, (_) => rnd.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    await prefs.setString(_deviceKey, id);
    return id;
  }
}
