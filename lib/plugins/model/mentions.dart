part of '../model.dart';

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
    // Android keyboards can extend composition back over the selected
    // mention when a suffix is typed. Retain its placeholder and advance.
    final composingName = composing != null && composing.start < m.end && composing.end > start;
    plain(cursor, start);
    // A placeholder takes exactly the UTF-16 slot of @ in RenderEditable.
    if (icon != null) {
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ExcludeSemantics(child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 4),
          child: SizedBox.square(
            dimension: style?.fontSize ?? 16,
            child: FittedBox(child: icon(token.substring(1))),
          ),
        )),
      ));
    }
    spans.add(
      TextSpan(
        text: icon == null ? token : token.substring(1),
        style: TextStyle(
          color: icon == null ? AppColors.action : null,
          fontWeight: FontWeight.bold,
          decoration: composingName ? TextDecoration.underline : null,
        ),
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
