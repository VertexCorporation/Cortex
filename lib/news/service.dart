// lib/news/service.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../initialization.dart';
import '../internet.dart';
import 'data.dart';

enum NewsState {
  initial,
  loading,
  success,
}

class NewsService with ChangeNotifier {
  late Dio _dio;
  late AppInitializer _appInitializer;
  late InternetProvider _internetProvider;

  bool _disposed = false;
  bool _retryWhenOnline = false;
  bool _diskRead = false;
  String? _version;
  DateTime? _lastCheck;
  Future<void>? _pending;
  List<NewsArticle>? _feed;

  NewsService({
    required Dio dio,
    required AppInitializer appInitializer,
    required InternetProvider internetProvider,
  }) {
    _dio = dio;
    _appInitializer = appInitializer;
    _internetProvider = internetProvider;
    _internetProvider.addListener(_onConnectivityChanged);
    debugPrint("[NewsService] 🟢 Instance created.");
  }

  @override
  void dispose() {
    _internetProvider.removeListener(_onConnectivityChanged);
    _disposed = true;
    super.dispose();
  }

  void updateDependencies({
    required AppInitializer appInitializer,
    required Dio dio,
    required InternetProvider internetProvider,
  }) {
    _appInitializer = appInitializer;
    _dio = dio;
    if (_internetProvider != internetProvider) {
      _internetProvider.removeListener(_onConnectivityChanged);
      _internetProvider = internetProvider;
      _internetProvider.addListener(_onConnectivityChanged);
    }
  }

  void _onConnectivityChanged() {
    if (_internetProvider.isConnected && _retryWhenOnline) {
      unawaited(forceRefreshCurrentLanguage());
    }
  }

  NewsState _state = NewsState.initial;
  NewsState get state => _state;
  List<NewsArticle> get articles => _feed ?? const [];

  static const _key = 'news_snapshot_v4';
  static const _endpoint =
      'https://europe-west1-vertex-ai-1618.cloudfunctions.net/getNewsCacheUrl';

  // Every article already contains all translations.
  Future<void> loadNewsForLanguage(String languageCode) => _load(false);
  Future<void> forceRefreshCurrentLanguage() => _load(true);

  Future<void> _load(bool force) {
    if (_disposed) return Future.value();
    if (_pending != null) return _pending!;
    final last = _lastCheck;
    if (!force && last != null && DateTime.now().difference(last).abs() <
        const Duration(minutes: 1)) {
      return Future.value();
    }
    return _pending = Future<void>.microtask(_refresh)
        .whenComplete(() { _pending = null; });
  }

  void _show(List<NewsArticle> items) {
    _feed = items;
    _state = NewsState.success;
    if (!_disposed) notifyListeners();
  }

  Future<void> _refresh() async {
    if (!_diskRead) {
      _diskRead = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_key);
        if (raw != null) {
          final snapshot = jsonDecode(raw) as Map<String, dynamic>;
          final items = _parseAndValidateArticles(snapshot['body'] as String);
          _version = snapshot['version'] as String?;
          _show(items);
        } else {
          final old = prefs.getString('news_cache_data_v3');
          if (old != null) _show(_parseAndValidateArticles(old));
        }
      } catch (_) { /* Ignore corrupt or inaccessible disk state. */ }
    }
    if (_disposed) return;
    if (_feed == null) {
      _state = NewsState.loading;
      notifyListeners();
    }
    try {
      await _appInitializer.onCoreServicesReady.timeout(const Duration(seconds: 10));
      if (!_internetProvider.isConnected) throw StateError('Offline');
      final response = await _dio.post(_endpoint,
        data: jsonEncode({'data': _version == null ? null : {'version': _version}}),
        options: Options(contentType: 'application/json',
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10)));
      final result = response.data['result'] as Map<String, dynamic>;
      if (_version != null && result['unchanged'] == true &&
          result['version'] == _version && _feed != null) {
        _retryWhenOnline = false;
        return;
      }
      final url = Uri.parse(result['signedUrl'] as String);
      if (url.scheme != 'https' || url.host.isEmpty) throw FormatException();
      final download = await _dio.get<List<int>>(url.toString(),
        options: Options(responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 12)));
      if (download.statusCode != 200) throw StateError('News unavailable');
      final body = utf8.decode(download.data!);
      final items = _parseAndValidateArticles(body);
      if (_disposed) return;
      _version = result['version'] as String?;
      _retryWhenOnline = false;
      _show(items);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode({'version': _version, 'body': body}));
      } catch (_) { /* The validated in-memory feed remains usable. */ }
    } catch (_) {
      _retryWhenOnline = true;
      if (_feed == null) _show(const []);
    } finally {
      _lastCheck = DateTime.now();
    }
  }

  List<NewsArticle> _parseAndValidateArticles(String jsonString) {
    try {
      final List<dynamic> jsonData = json.decode(jsonString);
      final allArticles = jsonData
          .map((json) => NewsArticle.fromJson(json as Map<String, dynamic>))
          .toList();
      return allArticles.where((article) => article.isValid).toList();
    } catch (e) {
      throw Exception('Failed to parse news articles: $e');
    }
  }

}
