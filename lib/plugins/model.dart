import 'dart:async';

import 'package:flutter/widgets.dart';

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
    final version = ++_generation;
    final accounts = ++_accounts;
    if (query != null) search = query;
    if (filter != null) category = filter;
    if (!api.current) return;
    final key = (search, category);
    final cached = _pages[key];
    if (!more &&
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
    try {
      final data = await api.request(
        'getIntegrations',
        query: {
          'lang': language,
          'limit': 40,
          'compact': 1,
          'search': search,
          'category': category,
          if (more) 'cursor': cursor,
        },
      );
      if (_closed || version != _generation || !api.current) return;
      if (data['items'] is! List) {
        throw const FormatException('Missing plugin list');
      }
      final page = _read(data['items']).toList();
      if (prepare != null) {
        _prepare([...page, ..._read(data['installed'])]);
      }
      if (_closed || version != _generation || !api.current) return;
      if (accounts == _accounts && data['installed'] is List) {
        _updateInstalled(data);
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

  void _prepare(Iterable<Plugin> plugins) {
    final callback = prepare;
    if (callback != null) {
      unawaited(
        Future<void>.sync(() => callback(plugins)).catchError((Object _) {}),
      );
    }
  }

  Future<void> refreshAccounts() async {
    if (_closed) return;
    final version = ++_accounts;
    final data = await api.request(
      'getIntegrations',
      query: {'lang': language, 'installedOnly': 1, 'compact': 1},
    );
    if (_closed || version != _accounts || !api.current) return;
    _prepare(_read(data['installed']));
    if (_closed || version != _accounts || !api.current) return;
    _updateInstalled(data);
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

class PluginMention {
  const PluginMention(this.start, this.end, this.query);
  final int start, end;
  final String query;
  static final _before = RegExp(r'(?:^|[\s(\[{])@([\w-]{0,80})$');
  static final _after = RegExp(r'^[\w-]*');
  static PluginMention? at(TextEditingValue value) {
    final cursor = value.selection.extentOffset;
    if (!value.selection.isCollapsed ||
        cursor < 0 ||
        cursor > value.text.length ||
        !value.composing.isCollapsed) {
      return null;
    }
    final match = _before.firstMatch(value.text.substring(0, cursor));
    if (match == null) return null;
    final query = match.group(1)!;
    return PluginMention(
      cursor - query.length - 1,
      cursor + _after.firstMatch(value.text.substring(cursor))!.end,
      query,
    );
  }

  TextEditingValue insert(String text, String slug) {
    final trailing = end < text.length && RegExp(r'\s').hasMatch(text[end]);
    final token = '@$slug${trailing ? '' : ' '}';
    return TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(
        offset: start + token.length + (trailing ? 1 : 0),
      ),
    );
  }
}

// An @-string in pasted, dictated or historical text grants no capabilities.
class PluginDraft {
  final _selected = <String, Plugin>{};
  String? _uid;
  void select(String uid, Plugin plugin) {
    if (_uid != uid) clear();
    _uid = uid;
    _selected[plugin.slug] = plugin;
  }

  List<Plugin> active(String uid) =>
      _uid == uid ? List.unmodifiable(_selected.values) : const [];
  void remove(String slug) => _selected.remove(slug);
  void retain(String text) {
    if (_selected.isEmpty) return;
    final tokens = RegExp(r'(?:^|[\s(\[{])@([a-z0-9_-]+)(?=$|[\s,.!?;:)\]}])')
        .allMatches(text)
        .map((m) => m[1])
        .toSet();
    _selected.removeWhere((key, _) => !tokens.contains(key));
  }

  List<Plugin> snapshot(String uid, String text) {
    retain(text);
    return _uid == uid ? List.unmodifiable(_selected.values) : const [];
  }

  void clear() {
    _uid = null;
    _selected.clear();
  }
}
