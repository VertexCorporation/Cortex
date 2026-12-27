import 'dart:async';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cortex/network/fulcrum_http.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import 'model.dart';

class PluginFailure implements Exception {
  const PluginFailure(this.code);
  final String code;
}

class PluginClient implements PluginApi, PluginPreview {
  PluginClient(this.uid);
  @override
  final String uid;

  static String? get signedIn {
    final user = FirebaseAuth.instance.currentUser;
    return user == null || user.isAnonymous ? null : user.uid;
  }

  @override
  bool get current => signedIn == uid;
  @override
  Stream<bool> get session => FirebaseAuth.instance
      .userChanges()
      .map((user) => user?.uid == uid && user?.isAnonymous == false)
      .distinct();

  // Never install automatic retries on a potentially mutating request.
  static final _http =
      createFulcrumHttp(
          BaseOptions(
            baseUrl: 'https://europe-west1-vertex-ai-1618.cloudfunctions.net/',
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 95),
            followRedirects: false,
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final trace = options.extra.remove('metadataClock') as Stopwatch?;
              if (kDebugMode && trace != null) {
                debugPrint('[Plugins] ${options.path} App Check interceptor '
                    '${trace.elapsedMilliseconds}ms');
                trace.reset();
              }
              // App Check may have awaited token refresh since the initial session check.
              final valid = options.extra.remove('valid') as bool Function();
              if (!valid()) {
                handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.cancel,
                  ),
                );
                return;
              }
              handler.next(options);
            },
          ),
        );

  // The startup warmup, catalog and picker can ask for the same page before
  // any one of them has finished. Scope the shared first read to a session.
  static final _pages = <(String, String), ({Json data, DateTime expires})>{};
  static final _initial = <(String, String), Future<Json>>{};
  static StreamSubscription<User?>? _session;
  static String? _owner;
  static Json? freshPage(String uid, String language) {
    final page = _pages[(uid, language)];
    if (_owner != uid || page == null || !page.expires.isAfter(DateTime.now())) {
      return null;
    }
    return page.data;
  }

  static String _key(String language) => 'plugin_public_v1_$language';

  @override
  Future<List<Plugin>> preview(String language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(language));
      if (raw == null || raw.length > 160000) return [];
      final data = jsonDecode(raw) as Json;
      final age = DateTime.now().millisecondsSinceEpoch - (data['saved'] as int);
      if (age < 0 || age > const Duration(days: 1).inMilliseconds) return [];
      return (data['items'] as List).whereType<Json>().map(Plugin.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _savePreview(String language, List<dynamic> items) async {
    try {
      final rows = [
        for (final item in items.whereType<Json>().take(40))
          {
            for (final field in ['name', 'slug', 'description', 'logo', 'toolsCount'])
              if (item[field] is String || item[field] is num) field: item[field],
          },
      ];
      if (rows.isEmpty) return;
      final data = jsonEncode({'saved': DateTime.now().millisecondsSinceEpoch, 'items': rows});
      if (data.length > 160000) return;
      await (await SharedPreferences.getInstance()).setString(_key(language), data);
    } catch (_) {
      // A disk error must not discard an otherwise valid network response.
    }
  }

  static void clearCatalog() {
    _initial.clear();
    _pages.clear();
  }

  @override
  Future<Json> request(
    String endpoint, {
    Json? query,
    Json? body,
    bool Function()? active,
  }) async {
    if (!current) throw const PluginFailure('cancelled');
    if (_owner != uid) {
      clearCatalog();
      _owner = uid;
      unawaited(_session?.cancel());
      if (!current) throw const PluginFailure('cancelled');
      _session = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user?.uid != _owner) clearCatalog();
      });
    }
    if (body != null || query?['installedOnly'] != null) clearCatalog();
    if (endpoint == 'getIntegrations' && body == null && active == null &&
        query != null && query['compact'] == 1 && query['allowPartial'] == 1 &&
        query['category'] == '' && query['cursor'] == null &&
        query['search'] is String && (query['search'] as String).isNotEmpty) {
      final term = (query['search'] as String).toLowerCase();
      final page = freshPage(uid, query['lang'] as String);
      final installed = page?['installed'];
      if (installed is List && page != null) {
        final matches = installed.whereType<Json>().where((row) =>
            row['slug'] == term || row['name']?.toString().toLowerCase() == term).toList();
        if (matches.isNotEmpty) return {'installed': installed, 'items': matches};
      }
    }
    if (endpoint != 'getIntegrations' ||
        body != null ||
        active != null ||
        query?['limit'] != 40 ||
        query?['compact'] != 1 ||
        query?['search'] != '' ||
        query?['category'] != '' ||
        query?['cursor'] != null) {
      return _request(endpoint, query: query, body: body, active: active);
    }
    final key = (uid, query!['lang'] as String);
    final page = _pages[key];
    if (page != null && page.expires.isAfter(DateTime.now())) return page.data;
    final pending = _initial.putIfAbsent(
      key,
      () => _request(endpoint, query: query),
    );
    try {
      final result = await pending;
      if (!current) throw const PluginFailure('cancelled');
      if (identical(_initial[key], pending) &&
          result['accountsUnavailable'] != true &&
          result['items'] is List &&
          (result['items'] as List).isNotEmpty) {
        unawaited(_savePreview(key.$2, result['items'] as List));
        _pages[key] = (
          data: result,
          expires: DateTime.now().add(const Duration(minutes: 3)),
        );
      }
      return result;
    } finally {
      if (identical(_initial[key], pending)) _initial.remove(key);
    }
  }

  static bool _retryableRead(String endpoint) =>
      endpoint == 'getIntegrations' ||
      endpoint == 'discoverIntegrationTools' ||
      endpoint == 'getIntegrationTool';

  Future<Json> _request(
    String endpoint, {
    Json? query,
    Json? body,
    bool Function()? active,
  }) async {
    // One deadline covers auth, App Check, transport and the single GET retry.
    // Connection and tool operations retain their original timeout and no replay.
    if (!_retryableRead(endpoint) || body != null) {
      return _sendRequest(endpoint, query: query, body: body, active: active);
    }
    final cancel = CancelToken();
    return _sendRequest(
      endpoint,
      query: query,
      active: () => !cancel.isCancelled && (active?.call() ?? true),
      cancel: cancel,
    ).timeout(const Duration(seconds: 18), onTimeout: () {
      if (kDebugMode) debugPrint('[Plugins] $endpoint metadata deadline');
      cancel.cancel('Metadata deadline');
      throw PluginFailure(endpoint == 'getIntegrations' ? 'unavailable' : 'metadata_timeout');
    });
  }

  Future<Json> _sendRequest(
    String endpoint, {
    Json? query,
    Json? body,
    bool Function()? active,
    CancelToken? cancel,
  }) async {
    void check() {
      if (!current || active?.call() == false) {
        throw const PluginFailure('cancelled');
      }
    }

    check();
    final user = FirebaseAuth.instance.currentUser!;
    // Restrict diagnostics to known metadata paths. Never log queries,
    // credentials, account details, tool arguments or response bodies.
    final trace = kDebugMode && cancel != null ? (Stopwatch()..start()) : null;
    var token = await user.getIdToken();
    if (trace != null) {
      debugPrint('[Plugins] $endpoint auth ${trace.elapsedMilliseconds}ms');
    }
    check();
    if (token == null) throw const PluginFailure('auth');
    Future<Json> send() async {
      check();
      trace?.reset();
      final response = await _http.request<Json>(
        endpoint,
        cancelToken: cancel,
        queryParameters: query,
        data: body,
        options: Options(
          method: body == null ? 'GET' : 'POST',
          // A 95s transport wait otherwise consumes the entire 18s metadata
          // deadline, leaving the retry unreachable on a stalled response.
          receiveTimeout: cancel == null ? null : const Duration(seconds: 8),
          headers: {'Authorization': 'Bearer $token'},
          extra: {
            'valid': () => current && active?.call() != false,
            'metadataClock': ?trace,
          },
        ),
      );
      if (trace != null) {
        debugPrint('[Plugins] $endpoint response ${response.statusCode} '
            '${trace.elapsedMilliseconds}ms');
      }
      check();
      return response.data!;
    }

    try {
      try {
        return await send();
      } on DioException catch (e) {
        // Only replay explicitly allowed metadata reads. Never repeat connection or tool actions.
        if (body != null || !_retryableRead(endpoint)) rethrow;
        check();
        final status = e.response?.statusCode;
        if (trace != null) {
          debugPrint('[Plugins] $endpoint ${e.type.name} status=$status '
              '${trace.elapsedMilliseconds}ms');
        }
        if (status == 401) {
          final response = e.response?.data;
          if (response is Map && response['error'] == 'APP_CHECK_REQUIRED') {
            await FirebaseAppCheck.instance.getToken(true);
          } else {
            token = await user.getIdToken(true);
          }
          check();
          if (token == null) throw const PluginFailure('auth');
        } else if ((status == 429 && e.response?.headers.value('retry-after') == null) ||
            status == 502 || status == 503 || status == 504 ||
            status == 408 || e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.receiveTimeout) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        } else {
          rethrow;
        }
        return await send();
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      throw PluginFailure(
        data is Map && data['code'] is String ? data['code'] : 'unavailable',
      );
    }
  }

  @override
  Future<void> open(Uri link) async {
    if (!current ||
        link.scheme != 'https' ||
        link.host.isEmpty ||
        link.userInfo.isNotEmpty ||
        !await launchUrl(link, mode: LaunchMode.externalApplication)) {
      throw const PluginFailure('connection');
    }
  }
}
