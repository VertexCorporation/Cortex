// lib/chat/services/voice_catalog.dart
//
// The set of voices Cortex can speak with, and which one this user picked.
//
// The list lives in Firestore (`server/voice`) rather than in the app, so
// voices can be added, reordered or replaced without shipping a release. The
// choice itself is local — it is a preference, not account state, and it should
// survive being offline.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tts_remote.dart';

/// One selectable voice, as published in `server/voice.voices`.
/// How a voice is grouped in the picker. Anything the catalog does not label
/// falls into [unspecified] and is listed last rather than guessed at.
enum VoiceGender { male, female, unspecified }

class CortexVoice {
  const CortexVoice({
    required this.id,
    required this.name,
    this.description,
    this.gender = VoiceGender.unspecified,
  });

  final String id;
  final String name;
  final VoiceGender gender;

  /// Optional one-line character note ("warm, conversational"), shown under the
  /// name so the list is scannable without playing every sample.
  final String? description;

  static CortexVoice? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'] ?? raw['voiceId'] ?? raw['voice_id'];
    final name = raw['name'];
    if (id is! String || id.trim().isEmpty) return null;
    return CortexVoice(
      id: id.trim(),
      name: name is String && name.trim().isNotEmpty ? name.trim() : id.trim(),
      gender: _genderFrom(raw['gender']),
      description:
          raw['description'] is String &&
              (raw['description'] as String).trim().isNotEmpty
          ? (raw['description'] as String).trim()
          : null,
    );
  }

  static VoiceGender _genderFrom(dynamic raw) {
    if (raw is! String) return VoiceGender.unspecified;
    switch (raw.trim().toLowerCase()) {
      case 'male':
        return VoiceGender.male;
      case 'female':
        return VoiceGender.female;
      default:
        return VoiceGender.unspecified;
    }
  }
}

/// Stable gender-aware casting from published voice identities. Catalog
/// reordering cannot change the cast; explicit server assignments win.
List<String?> resolveFlowVoices(
  List<CortexVoice> voices, {
  Map<String, String> configured = const {},
}) {
  final used = <String>{};
  final sorted = [...voices]..sort((a, b) => a.id.compareTo(b.id));
  final result = <String?>[];
  for (final slot in ['blue', 'red', 'green', 'yellow']) {
    final gender = slot == 'blue' || slot == 'green'
        ? VoiceGender.female
        : VoiceGender.male;
    final eligible = sorted
        .where((v) => v.gender == gender && !used.contains(v.id))
        .toList();
    final preferred = eligible.where((v) => v.id == configured[slot]).toList();
    final voice = preferred.isNotEmpty ? preferred.first : eligible.firstOrNull;
    result.add(voice?.id);
    if (voice != null) used.add(voice.id);
  }
  return List.unmodifiable(result);
}

enum VoiceLoadError { network, server }

List<CortexVoice> parseVoices(Object? raw) {
  if (raw == null) return const [];
  final Iterable<dynamic> rows;
  if (raw is List) {
    rows = raw;
  } else if (raw is Map) {
    rows = raw.entries.map(
      (e) => e.value is Map
          ? {'id': e.key, ...(e.value as Map)}
          : {'id': e.key, 'name': e.value},
    );
  } else {
    throw const FormatException('Invalid voices');
  }
  final seen = <String>{};
  final voices = rows
      .map(CortexVoice.fromMap)
      .whereType<CortexVoice>()
      .where((v) => seen.add(v.id))
      .toList(growable: false);
  if (rows.isNotEmpty && voices.isEmpty) {
    throw const FormatException('No valid voices');
  }
  return voices;
}

typedef VoiceSnapshot = ({Map<String, dynamic>? data, bool cached});

Future<VoiceSnapshot> readPublishedVoices(
  Future<VoiceSnapshot> Function() primary,
  Future<Map<String, dynamic>?> Function() fallback,
) async {
  VoiceSnapshot? snapshot;
  Object? failure;
  try {
    snapshot = await primary().timeout(const Duration(seconds: 5));
    if (parseVoices(snapshot.data?['voices']).isNotEmpty) return snapshot;
  } catch (error) {
    failure = error;
  }
  try {
    final data = await fallback().timeout(const Duration(seconds: 6));
    if (parseVoices(data?['voices']).isNotEmpty) {
      return (data: data, cached: false);
    }
  } catch (error) {
    failure ??= error;
  }
  if (failure != null) throw failure;
  return snapshot!;
}

Future<VoiceSnapshot> _readCatalog() async {
  final doc = await FirebaseFirestore.instance
      .collection('server')
      .doc('voice')
      .get();
  return (data: doc.data(), cached: doc.metadata.isFromCache);
}

class VoiceCatalogProvider extends ChangeNotifier {
  VoiceCatalogProvider({Future<VoiceSnapshot> Function()? read})
    : _read = read ??
          (() => readPublishedVoices(
            _readCatalog,
            RemoteTtsService.instance.publishedCatalog,
          )) {
    if (read == null) {
      _auth = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null || _disposed || _hasLoaded) return;
        if (_isLoading) {
          _retryAfterAuth = true;
        } else {
          unawaited(load());
        }
      });
    }
  }

  StreamSubscription<User?>? _auth;
  bool _retryAfterAuth = false;
  final Future<VoiceSnapshot> Function() _read;

  static const String _prefsKey = 'selected_voice_id';

  List<CortexVoice> _voices = const [];
  String? _defaultVoiceId;
  String? _selectedVoiceId;
  bool _isLoading = false;
  bool _hasLoaded = false;
  VoiceLoadError? error;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    unawaited(_auth?.cancel());
    super.dispose();
  }

  Map<String, String> _flowVoiceIds = {};
  List<String?> get flowVoiceIds =>
      resolveFlowVoices(_voices, configured: _flowVoiceIds);
  List<CortexVoice> get voices => _voices;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;

  /// Null until the user picks one, which is the signal to let the server
  /// decide. The distinction matters: "no choice" should follow the published
  /// default as it changes, rather than pinning whatever it happened to be.
  String? get selectedVoiceId => _selectedVoiceId;

  /// What to send with a synthesis request. Null means "server decides".
  String? get effectiveVoiceId => _selectedVoiceId ?? _defaultVoiceId;

  CortexVoice? get selectedVoice {
    final id = effectiveVoiceId;
    if (id == null) return null;
    for (final voice in _voices) {
      if (voice.id == id) return voice;
    }
    return null;
  }

  /// Reads the stored choice, then the published list. The choice is read first
  /// so a slow or failed catalog fetch does not make the settings row look
  /// unset to someone who has already chosen.
  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && _voices.isNotEmpty && !force) return;

    _isLoading = true;
    error = null;
    if (!_disposed) notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_prefsKey);
      if (_selectedVoiceId == null &&
          stored != null &&
          stored.trim().isNotEmpty) {
        _selectedVoiceId = stored.trim();
        _publish();
      }
    } catch (e) {
      debugPrint("[VoiceCatalog] Could not read stored voice: $e");
    }

    try {
      final snapshot = await _read().timeout(const Duration(seconds: 12));
      final data = snapshot.data;
      if (snapshot.cached) error = VoiceLoadError.network;
      final parsed = parseVoices(data?['voices']);
      if (parsed.isEmpty && _voices.isNotEmpty) {
        error ??= VoiceLoadError.server;
      } else if (error == null || _voices.isEmpty) {
        _voices = parsed;
        final id = data?['defaultVoiceId'];
        _defaultVoiceId = id is String && id.trim().isNotEmpty
            ? id.trim()
            : null;
        final configured = data?['flowVoiceIds'];
        _flowVoiceIds = {
          if (configured is Map)
            for (final entry in configured.entries)
              if (entry.key is String && entry.value is String)
                entry.key as String: entry.value as String,
        };
      }
      _hasLoaded = error == null;
    } catch (e) {
      error =
          e is TimeoutException ||
              (e is FirebaseException &&
                  [
                    'unavailable',
                    'deadline-exceeded',
                    'network-request-failed',
                  ].contains(e.code))
          ? VoiceLoadError.network
          : VoiceLoadError.server;
      _hasLoaded = false;
    }
    // A voice can be retired between releases. Drop a stale selection rather
    // than sending an id the provider will reject.
    if (error == null &&
        _selectedVoiceId != null &&
        _voices.isNotEmpty &&
        !_voices.any((v) => v.id == _selectedVoiceId)) {
      debugPrint(
        "[VoiceCatalog] Stored voice is no longer published; clearing.",
      );
      _selectedVoiceId = null;
      await unawaitedClear();
    }

    _publish();
    _isLoading = false;
    if (!_disposed) notifyListeners();
    if (_retryAfterAuth && !_disposed) {
      _retryAfterAuth = false;
      if (!_hasLoaded && error == VoiceLoadError.server) {
        unawaited(load(force: true));
      }
    }
  }

  /// Voice mode reads the id off the TTS service rather than this provider, so
  /// every change has to be pushed there.
  void _publish() {
    RemoteTtsService.instance.activeVoiceId = effectiveVoiceId;
  }

  Future<bool> select(String voiceId) async {
    final trimmed = voiceId.trim();
    if (!_voices.any((v) => v.id == trimmed)) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_prefsKey, trimmed)) return false;
      _selectedVoiceId = trimmed;
      _publish();
      if (!_disposed) notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Returns to whatever the server publishes as the default.
  Future<void> clearSelection() async {
    if (_selectedVoiceId == null) return;
    _selectedVoiceId = null;
    _publish();
    if (!_disposed) notifyListeners();
    await unawaitedClear();
  }

  Future<void> unawaitedClear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (e) {
      debugPrint("[VoiceCatalog] Could not clear stored voice: $e");
    }
  }
}
