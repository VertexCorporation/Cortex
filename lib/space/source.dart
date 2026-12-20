import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// The display copy is not evidence that a picked Android document still exists.
/// Only picker results may register a source, never model-authored attachments.
class SpaceSource {
  static const channel = MethodChannel('com.vertex.cortex/space');

  static String _key(String path) =>
      'space.source.${sha256.convert(utf8.encode(p.normalize(path)))}';

  static String? uri(SharedPreferences prefs, String path) =>
      prefs.getString(_key(path));

  static Future<void> remember(String path, String? identifier) async {
    if (kIsWeb || !Platform.isAndroid || identifier == null) return;
    final source = Uri.tryParse(identifier);
    if (source == null || source.scheme != 'content' || source.authority.isEmpty) return;
    try {
      final granted = await channel.invokeMethod<bool>('retain', identifier);
      // GET_CONTENT-only providers can still be queried during this session.
      // An inaccessible source is excluded from Space, without touching chat.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(path), identifier);
      if (granted != true) debugPrint('[Space] Temporary document access only');
    } on Exception {
      // Availability tracking must never prevent a chat attachment from sending.
      debugPrint('[Space] Could not retain document source');
    }
  }

  static Future<bool> exists(String identifier) async {
    try {
      return await channel.invokeMethod<bool>('exists', identifier) ?? true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }
}
