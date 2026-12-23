import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationToken {
  static const _store = FlutterSecureStorage();
  static const _key = 'security.fcm.v1';

  // Only use a token after its owner has successfully registered it.
  static Future<String?> read(SharedPreferences prefs) async {
    final legacy = prefs.getString('fcm_token');
    try {
      final saved = await _store.read(key: _key);
      if (legacy != null && saved == null) {
        await _store.write(key: _key, value: legacy);
      }
      return saved ?? legacy;
    } catch (_) {
      // The messaging SDK can supply a fresh token after device unlock.
      return null;
    } finally {
      if (legacy != null) await prefs.remove('fcm_token');
    }
  }

  static Future<void> save(
    SharedPreferences prefs,
    String token,
    String owner,
  ) async {
    await prefs.remove('fcm_owner');
    await prefs.remove('fcm_token');
    await _store.write(key: _key, value: token);
    await prefs.setString('fcm_owner', owner);
  }

  static Future<String?> clear(SharedPreferences prefs) async {
    await prefs.remove('fcm_owner');
    final token = await read(prefs);
    try {
      await _store.delete(key: _key);
    } catch (_) {
      // Owner is already gone. Never reuse this token as a login fallback.
    }
    return token;
  }
}
