import 'dart:async';
import 'dart:convert';

import '../theme.dart';

import 'package:flutter/widgets.dart';

part 'model/mentions.dart';

typedef Json = Map<String, dynamic>;

class Plugin {
  const Plugin(
    this.slug,
    this.name, {
    this.description = '',
    this.logo,
    this.categories = const {},
    this.tools = 0,
    this.account,
    this.permission = 'ask',
  });
  final String slug, name, description, permission;
  final String? logo, account;
  final Map<String, String> categories;
  final int tools;
  bool get connected => account?.isNotEmpty == true;

  factory Plugin.fromJson(Json item) => Plugin(
    item['slug'],
    item['name'],
    description: item['description'] ?? '',
    logo: item['logo'],
    tools:
        int.tryParse('${item['toolsCount']}') ??
        (item['toolsCount'] is num
            ? (item['toolsCount'] as num).toInt()
            : null) ??
        0,
    categories: {
      for (final c
          in (item['categories'] is List
                  ? item['categories'] as List
                  : const [])
              .whereType<Map>())
        if (c['id'] is String && c['id'] != '')
          c['id'] as String: (c['name'] ?? c['id']).toString(),
    },
    account: item['connected'] == true ? item['connectedAccountId'] : null,
    permission: item['permission'] ?? 'ask',
  );

  bool matches(String query) =>
      '$slug $name'.toLowerCase().contains(query.toLowerCase());
}

abstract interface class PluginApi {
  String get uid;
  bool get current;
  Stream<bool> get session;
  Future<Json> request(
    String endpoint, {
    Json? query,
    Json? body,
    bool Function()? active,
  });
  Future<void> open(Uri link);
}

// Disk previews are display-only. They never supply account bindings.
abstract interface class PluginPreview {
  Future<List<Plugin>> preview(String language);
}

class PluginCatalog extends ChangeNotifier {
  PluginCatalog(this.api, this.language, {this.prepare});
  final Future<void> Function(Iterable<Plugin>)? prepare;
  final PluginApi api;
  final String language;
  final _pages =
      <
        (String, String),
        ({List<Plugin> items, String? cursor, DateTime expires})
      >{};
  bool ready = false;
  bool accountsUnavailable = false;
  bool moreLoading = false;
  final items = <String, Plugin>{};
  final installed = <String, Plugin>{};
  final disconnected = <String>{};
  final categories = <String, String>{};
  String search = '', category = '';
  String displayedQuery = '';
  String displayedCategory = '';
  String? cursor;
  void invalidateSearch() {
    _generation++;
    loading = false;
    moreLoading = false;
    cursor = null;
  }

  bool loading = false, failed = false;
  int _generation = 0, _accounts = 0;
  bool _closed = false;

  static final _validSlug = RegExp(r'^[a-z0-9][a-z0-9_-]{0,79}$');
  static Iterable<Plugin> _read(dynamic list) sync* {
    if (list is! List) return;
    for (final row in list.whereType<Json>()) {
      if (row['slug'] is! String || !_validSlug.hasMatch(row['slug'])) continue;
      try {
        yield Plugin.fromJson(row);
      } on TypeError {
        continue;
      }
    }
  }

  void _updateInstalled(Json data) {
    disconnected.addAll(installed.keys);
    installed
      ..clear()
      ..addEntries(
        _read(data['installed'])
            .where((p) => p.connected)
            .map((p) => MapEntry(p.slug, p)),
      );
    disconnected.removeAll(installed.keys);
  }

  Future<void> load({String? query, String? filter, bool more = false}) async {
    if (_closed || (more && (loading || cursor == null))) return;
    if (loading &&
        (query ?? search) == search &&
        (filter ?? category) == category) {
      return;
    }
    final version = ++_generation;
    final accounts = _accounts;
    if (query != null) search = query;
    if (filter != null) category = filter;
    if (!api.current) return;
    final key = (search, category);
    final cached = _pages[key];
    if (!more &&
        !accountsUnavailable &&
        (filter != null || query != null) &&
        cached != null &&
        cached.expires.isAfter(DateTime.now())) {
      items
        ..clear()
        ..addEntries(cached.items.map((p) => MapEntry(p.slug, p)));
      cursor = cached.cursor;
      displayedCategory = category;
      displayedQuery = search;
      loading = failed = moreLoading = false;
      notifyListeners();
      return;
    }
    moreLoading = more;
    if (!more) {
      // Keep the current page until the response has passed the generation check.
      cursor = null;
    }
    loading = true;
    failed = false;
    notifyListeners();
    final source = api;
    if (!more && items.isEmpty && search.isEmpty && category.isEmpty &&
        source is PluginPreview) {
      unawaited(_preview(source as PluginPreview, version));
    }
    try {
      final data = await api.request(
        'getIntegrations',
        query: {
          'lang': language,
          'limit': 40,
          'compact': 1,
          'allowPartial': 1,
          'search': search,
          'category': category,
          if (more) 'cursor': cursor,
        },
      );
      if (_closed || version != _generation || !api.current) return;
      if (data['items'] is! List && data['installed'] is! List) {
        throw const FormatException('Missing plugin list');
      }
      final page = _read(data['items']).toList();
      // A restored account can be valid even when catalogue discovery
      // returns no public rows. Keep it usable without trusting disk grants.
      if (search.isEmpty && category.isEmpty && !more &&
          data['accountsUnavailable'] != true) {
        final seen = page.map((p) => p.slug).toSet();
        page.addAll(_read(data['installed']).where(
          (p) => p.connected && seen.add(p.slug),
        ));
      }
      if (page.isEmpty && search.isEmpty && category.isEmpty && !more) {
        throw const FormatException('Empty default catalog');
      }
      if (prepare != null) {
        _prepare([...page, ..._read(data['installed'])]);
      }
      if (_closed || version != _generation || !api.current) return;
      if (accounts == _accounts) {
        accountsUnavailable = data['accountsUnavailable'] == true;
        if (accountsUnavailable) {
          _pages.clear();
        } else if (data['installed'] is List) {
          _updateInstalled(data);
        }
      }
      if (!more) items.clear();
      displayedQuery = search;
      displayedCategory = category;
      for (final p in page) {
        items[p.slug] = p;
        categories.addAll(p.categories);
      }
      final next = data['nextCursor']?.toString();
      cursor = cursor == next || next == '' ? null : next;
      ready = true;
      if (accountsUnavailable) {
        failed = true;
        if (api is PluginPreview && data['accountsUnavailable'] == true) {
          unawaited(_recoverAccounts(version, accounts));
        }
        return;
      }
      if (_pages.length >= 12) _pages.remove(_pages.keys.first);
      if (items.length <= 200) {
        _pages[key] = (
          items: items.values.toList(),
          cursor: cursor,
          expires: DateTime.now().add(const Duration(minutes: 4)),
        );
      } else {
        _pages.remove(key);
      }
    } catch (_) {
      if (version == _generation) {
        failed = true;
        if (!more &&
            (displayedCategory != category || displayedQuery != search)) {
          items.clear();
        }
        displayedQuery = search;
        displayedCategory = category;
      }
    } finally {
      if (!_closed && version == _generation) {
        loading = moreLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _recoverAccounts(int version, int accounts) async {
    try {
      final response = await api.request('getIntegrations',
          query: {'lang': language, 'installedOnly': 1, 'compact': 1});
      if (_closed || !api.current || version != _generation ||
          accounts != _accounts || response['installed'] is! List ||
          response['accountsUnavailable'] == true) return;
      _updateInstalled(response);
      accountsUnavailable = failed = false;
      notifyListeners();
    } catch (_) {
      // Leave the public preview locked and keep manual retry available.
    }
  }

  Future<void> _preview(PluginPreview source, int version) async {
    final rows = await source.preview(language);
    if (_closed || version != _generation || !loading || !api.current ||
        items.isNotEmpty || rows.isEmpty) return;
    accountsUnavailable = true;
    for (final row in rows) {
      items[row.slug] = Plugin(row.slug, row.name, description: row.description,
          logo: row.logo, tools: row.tools, categories: row.categories);
    }
    notifyListeners();
  }

  void _prepare(Iterable<Plugin> plugins) {
    final callback = prepare;
    if (callback != null) {
      unawaited(
        Future<void>.sync(() => callback(plugins)).catchError((Object _) {}),
      );
    }
  }

  /// A successful write is authoritative even if the next catalog read fails.
  /// Invalidate older in-flight reads and never transfer a grant to a new link.
  bool applyAccountChange(Plugin target, String? mode) {
    if (_closed || !api.current || !target.connected ||
        installed[target.slug]?.account != target.account) {
      return false;
    }
    _accounts++;
    if (mode == null) {
      installed.remove(target.slug);
      disconnected.add(target.slug);
    } else {
      installed[target.slug] = Plugin(
        target.slug, target.name, description: target.description,
        logo: target.logo, categories: target.categories, tools: target.tools,
        account: target.account, permission: mode,
      );
    }
    notifyListeners();
    return true;
  }

  Future<void> refreshAccounts() async {
    if (_closed) return;
    final version = ++_accounts;
    final data = await api.request(
      'getIntegrations',
      query: {'lang': language, 'installedOnly': 1, 'compact': 1},
    );
    if (_closed || version != _accounts || !api.current) return;
    if (data['accountsUnavailable'] == true || data['installed'] is! List) throw const FormatException('Missing accounts');
    _prepare(_read(data['installed']));
    if (_closed || version != _accounts || !api.current) return;
    _updateInstalled(data);
    if (accountsUnavailable) failed = accountsUnavailable = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
