import 'dart:async';
import 'dart:convert';

import '../theme.dart';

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
      if (data['items'] is! List) {
        throw const FormatException('Missing plugin list');
      }
      final page = _read(data['items']).toList();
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
        cursor = null;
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
    if (data['installed'] is! List) throw const FormatException('Missing accounts');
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

// Only a tap can turn a suggestion into a selected app. Never send the
// message itself to catalog search or match an address such as x@gmail.com.
PluginMention? suggestedPlugin(TextEditingValue value, Iterable<String> slugs) {
  if (!value.selection.isCollapsed || !value.composing.isCollapsed ||
      value.text.length > 4096 || value.text.contains('@')) return null;
  for (final slug in slugs) {
    if (slug.length < 4 || !RegExp(r'^[a-z0-9_-]+$').hasMatch(slug)) continue;
    final match = RegExp(
      r'(?:^|[\s(])(' + RegExp.escape(slug) +
          r")(['’]?(?:ime|imi|imde|imden|im|ine|ini|den|de|e|i|a|dan|da|ı))?(?=$|[\s,!?)]|\.(?:\s|$))",
      caseSensitive: false,
    ).firstMatch(value.text);
    if (match != null) {
      final end = match.end - (match[2]?.length ?? 0);
      return PluginMention(end - slug.length, end, slug);
    }
  }
  return null;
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
    final suffix = end < text.length && "'’ʼ".contains(text[end]);
    final trailing = end < text.length && RegExp(r'\s').hasMatch(text[end]);
    final token = '@$slug${trailing || suffix ? '' : ' '}';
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
    _selected.removeWhere(
      (slug, plugin) => !pluginPattern([plugin.name, slug]).hasMatch(text),
    );
  }

  Iterable<String> get displayNames => _selected.values.map((p) => p.name);

  List<Plugin> snapshot(String uid, String text) {
    retain(text);
    return _uid == uid ? List.unmodifiable(_selected.values) : const [];
  }

  void clear() {
    _uid = null;
    _selected.clear();
  }
}

RegExp pluginPattern(Iterable<String> names) {
  final sorted = names.where((s) => s.isNotEmpty).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return RegExp(
    r'(?:^|[\s(\[{])(@(?:' +
        sorted.map(RegExp.escape).join('|') +
        r"))(?=$|[\s,.!?;:)\]}'’ʼ])",
    caseSensitive: false,
  );
}

Iterable<String> savedPluginNames(String? metadata) sync* {
  if (metadata == null) return;
  try {
    final raw = jsonDecode(metadata);
    if (raw is Map) {
      for (final entry in raw.entries) {
        final data = entry.value;
        if (data is Map && data['name'] is String) {
          yield data['name'] as String;
        } else {
          yield entry.key as String;
        }
      }
    }
  } on FormatException {
    return;
  }
}

TextSpan pluginSpan(String text, Iterable<String> names, TextStyle? style, {
  Widget Function(String name)? icon,
  TextRange? composing,
}) {
  if (names.isEmpty || !text.contains('@')) {
    return TextSpan(text: text, style: style);
  }
  final spans = <InlineSpan>[];
  var cursor = 0;
  void plain(int start, int end) {
    final range = composing;
    if (range == null || range.start >= end || range.end <= start) {
      spans.add(TextSpan(text: text.substring(start, end)));
      return;
    }
    if (start < range.start) spans.add(TextSpan(text: text.substring(start, range.start)));
    spans.add(TextSpan(
      text: text.substring(range.start.clamp(start, end).toInt(), range.end.clamp(start, end).toInt()),
      style: const TextStyle(decoration: TextDecoration.underline),
    ));
    if (range.end < end) spans.add(TextSpan(text: text.substring(range.end, end)));
  }

  for (final m in pluginPattern(names).allMatches(text)) {
    final token = m[1]!;
    final start = m.end - token.length;
    if (composing != null && composing.start < m.end && composing.end > start) continue;
    plain(cursor, start);
    // A placeholder takes exactly the UTF-16 slot of @ in RenderEditable.
    if (icon != null) {
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ExcludeSemantics(child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 4),
          child: icon(token.substring(1)),
        )),
      ));
    }
    spans.add(
      TextSpan(
        text: icon == null ? token : token.substring(1),
        style: TextStyle(color: icon == null ? AppColors.action : null, fontWeight: FontWeight.bold),
      ),
    );
    cursor = m.end;
  }
  plain(cursor, text.length);
  return TextSpan(style: style, children: spans);
}

class PluginTextController extends TextEditingController {
  PluginTextController(this.draft, {this.icon});
  final Widget Function(String name)? icon;

  @override
  set value(TextEditingValue next) {
    final old = super.value;
    final i = old.selection.extentOffset;
    // Join a typed suffix across the separator inserted by the picker.
    if (i > 0 && i <= old.text.length && old.selection.isCollapsed &&
        old.text[i - 1] == ' ' && next.text.length == old.text.length + 1 &&
        next.selection.isCollapsed && next.selection.extentOffset == i + 1 &&
        next.composing.isCollapsed && "'’ʼ".contains(next.text[i]) &&
        next.text.replaceRange(i, i + 1, '') == old.text &&
        draft.displayNames.isNotEmpty &&
        pluginPattern(draft.displayNames).allMatches(old.text).any((m) => m.end == i - 1)) {
      next = TextEditingValue(
        text: next.text.replaceRange(i - 1, i, ''),
        selection: TextSelection.collapsed(offset: i),
      );
    }
    super.value = next;
  }

  final PluginDraft draft;
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (!text.contains('@') || draft.displayNames.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    return pluginSpan(text, draft.displayNames, style, icon: icon,
        composing: withComposing && value.isComposingRangeValid && !value.composing.isCollapsed
            ? value.composing : null);
  }
}
