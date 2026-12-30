import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Shows Settings > Advanced. Off until chats can run on the user's own key;
/// otherwise a saved key would silently do nothing. To try it:
/// `flutter run --dart-define=ADVANCED_SETTINGS=true`.
const advancedSettingsEnabled = bool.fromEnvironment('ADVANCED_SETTINGS');

/// The names are stored on the device. Never rename one.
enum KeyProvider {
  openRouter('OpenRouter'),
  cloudflare('Cloudflare');

  const KeyProvider(this.title);
  final String title;
  bool get needsAccount => this == cloudflare;
}

enum KeyCheck { works, rejected, unavailable }

@immutable
class ApiKey {
  const ApiKey(this.secret, {this.account});

  final String secret;

  /// Cloudflare account id.
  final String? account;

  String get masked => '•••• ${secret.substring(secret.length - 4)}';

  /// Null when the input cannot be a key, so nothing malformed ever reaches a
  /// request header or path.
  static ApiKey? parse(KeyProvider provider, String secret, String account) {
    final key = secret.trim();
    final id = account.trim().toLowerCase();
    if (!RegExp(r'^[\x21-\x7E]{16,512}$').hasMatch(key)) return null;
    if (!provider.needsAccount) return ApiKey(key);
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) return null;
    return ApiKey(key, account: id);
  }

  /// Never let a log or crash report print the secret.
  @override
  String toString() => 'ApiKey(hidden)';
}

/// The user's own provider keys. They live only in the platform's secure
/// storage, per account, and are sent only to the provider they belong to.
class ApiKeys {
  ApiKeys({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  final Dio _dio;

  static String _id(String uid, KeyProvider provider) =>
      'security.apikey.v1.${sha256.convert(utf8.encode(uid))}.${provider.name}';

  Future<ApiKey?> read(String uid, KeyProvider provider) async {
    final raw = await _storage.read(key: _id(uid, provider));
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ApiKey.parse(
        provider,
        map['key'] as String,
        map['account'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String uid, KeyProvider provider, ApiKey key) =>
      _storage.write(
        key: _id(uid, provider),
        value: jsonEncode({'key': key.secret, 'account': ?key.account}),
      );

  Future<void> remove(String uid, KeyProvider provider) =>
      _storage.delete(key: _id(uid, provider));

  Future<void> removeAll(String uid) async {
    for (final provider in KeyProvider.values) {
      await remove(uid, provider);
    }
  }

  /// Asks the provider about the key without running a model.
  Future<KeyCheck> check(KeyProvider provider, ApiKey key) async {
    final url = switch (provider) {
      KeyProvider.openRouter => Uri.https('openrouter.ai', '/api/v1/key'),
      KeyProvider.cloudflare => Uri.https(
        'api.cloudflare.com',
        '/client/v4/accounts/${key.account}/ai/models/search',
        {'per_page': '1'},
      ),
    };
    try {
      final response = await _dio.getUri<void>(
        url,
        options: Options(
          headers: {'Authorization': 'Bearer ${key.secret}'},
          followRedirects: false,
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
        ),
      );
      return switch (response.statusCode) {
        200 => KeyCheck.works,
        401 || 403 => KeyCheck.rejected,
        // Cloudflare answers 400 to a malformed token and 404 to an unknown
        // account.
        400 || 404 when provider == KeyProvider.cloudflare => KeyCheck.rejected,
        _ => KeyCheck.unavailable,
      };
    } on DioException {
      return KeyCheck.unavailable;
    }
  }
}
