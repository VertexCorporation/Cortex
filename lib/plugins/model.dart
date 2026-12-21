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
    tools: item['toolsCount'] ?? 0,
    categories: {
      for (final c in item['categories'] ?? [])
        if (c['id'] != '') c['id'] as String: c['name'] as String,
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
    cursor = null;
  }

  bool loading = false, failed = false;
  int _generation = 0, _accounts = 0;
  bool _closed = false;

  static Iterable<Plugin> _read(dynamic list) => (list as List)
      .cast<Json>()
      .map(Plugin.fromJson)
      .where((p) => RegExp(r'^[a-z0-9][a-z0-9_-]{0,79}$').hasMatch(p.slug));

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
          'search': search,
          'category': category,
          if (more) 'cursor': cursor,
        },
      );
      if (_closed || version != _generation || !api.current) return;
      final page = _read(data['items']).toList();
      if (prepare != null) {
        await prepare!([...page, ..._read(data['installed'])]);
      }
      if (_closed || version != _generation || !api.current) return;
      if (accounts == _accounts) _updateInstalled(data);
      if (!more) items.clear();
      displayedQuery = search;
      displayedCategory = category;
      for (final p in page) {
        items[p.slug] = p;
        categories.addAll(p.categories);
      }
      cursor = cursor == data['nextCursor'] ? null : data['nextCursor'];
    } catch (_) {
      if (version == _generation) {
        failed = true;
        if (!more) items.clear();
        displayedQuery = search;
        displayedCategory = category;
      }
    } finally {
      if (!_closed && version == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshAccounts() async {
    if (_closed) return;
    final version = ++_accounts;
    final data = await api.request(
      'getIntegrations',
      query: {'lang': language, 'installedOnly': 1},
    );
    if (_closed || version != _accounts || !api.current) return;
    if (prepare != null) await prepare!(_read(data['installed']));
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
