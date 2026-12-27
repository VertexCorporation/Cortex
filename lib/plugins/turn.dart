import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'client.dart';
import 'model.dart';

typedef PluginApproval = Future<bool> Function(
  Plugin plugin,
  Json tool,
  Json args,
  bool Function() active,
);

/// Capabilities are local to one explicit send. They never enter ToolRegistry,
/// stored chat history or the next response's model instructions.
class PluginTurn {
  PluginTurn(this.api, List<Plugin> selected, this.active, this.approve, {this.implicit = false})
    : apps = {
        for (final p in selected)
          if (p.connected && p.permission != 'off') p.slug: p,
      };
  final PluginApi api;
  final bool Function() active;
  final PluginApproval approve;
  final bool implicit;
  void Function(String name, bool waiting)? onApproval;
  final Map<String, Plugin> apps;
  final String id = const Uuid().v4();
  final _actions = <String, Json>{};
  final _attempts = <String, Future<String>>{};
  final _blocked = <String>{};
  static const discover = 'cortex_plugin_discover';
  static const stopped = 'Action not available. Do not retry or claim success.';
  String activity(String name) {
    if (name == discover && apps.length == 1) {
      return 'discover:${apps.values.single.name}';
    }
    final tool = _actions[name];
    if (tool == null) return name;
    return "plugin:${apps[tool['toolkitSlug']]!.name} | ${tool['name']}";
  }

  bool get started => _attempts.isNotEmpty;
  bool get live => api.current && active();

  // Use the actual selected slugs, never a pasted @mention, a previous
  // turn, account IDs or user-supplied display names as instructions.
  String get routingHint {
    if (!live || apps.isEmpty) return '';
    final names = apps.keys.where((slug) =>
        RegExp(r'^[a-z0-9][a-z0-9_-]{0,79}$').hasMatch(slug)).join(', ');
    if (names.isEmpty) return '';
    return 'Connected apps selected for this turn: $names. '
        'For an app request, call the matching cortex_plugin_action function. '
        'If none matches, call cortex_plugin_discover with the app slug and '
        'a short English capability query. Use only returned results. '
        'Do not perform any action the user did not request.';
  }

  List<Json> get definitions => !live || apps.isEmpty
      ? []
      : [
          _function(
            discover,
            'Use already discovered cortex_plugin_action functions directly when suitable. Otherwise find more actions in the selected app using short English capability keywords, never private data.',
            {
              'type': 'object',
              'properties': {
                'app': {'type': 'string', 'enum': apps.keys.toList()},
                'query': {'type': 'string', 'maxLength': 120},
              },
              'required': ['app', 'query'],
              'additionalProperties': false,
            },
          ),
          for (final entry in _actions.entries)
            if (!_blocked.contains(entry.value['toolkitSlug']))
              _function(
                entry.key,
                '${entry.value['toolkitSlug']}: ${entry.value['name']}. ${entry.value['description']}',
                entry.value['inputParameters'],
              ),
        ];

  Json _function(String name, String description, Json parameters) => {
    'type': 'function',
    'function': {
      'name': name,
      'description': description.length > 900
          ? description.substring(0, 900)
          : description,
      'parameters': parameters,
    },
  };

  Future<String> call(String name, String raw) async {
    if (!live || raw.length > 64000) return stopped;
    try {
      final args = jsonDecode(raw);
      if (args is! Json) return 'Expected a JSON object.';
      if (name == discover) return await _discover(args);
      final action = _actions[name];
      if (action == null) return stopped;
      final plugin = apps[action['toolkitSlug']];
      if (plugin == null || _blocked.contains(plugin.slug)) return stopped;
      if (!_valid(action['inputParameters'], args)) {
        return 'Invalid arguments. Check the function schema.';
      }
      final key = jsonEncode([action['slug'], _sorted(args)]);
      return await _attempts.putIfAbsent(
        key,
        () => _execute(name, plugin, action, args),
      );
    } on FormatException {
      return 'Invalid JSON arguments.';
    } on PluginFailure catch (error) {
      return 'Plugin unavailable (${error.code}). $stopped';
    } catch (_) {
      return stopped;
    }
  }

  // Resolve the explicitly chosen toolkit before asking the model. No prompt
  // text, old conversation data or action arguments go to the search endpoint.
  Future<String>? _preparation;
  Future<String> prepare() => _preparation ??= _prepare();

  Future<String> _prepare() async {
    if (!live || apps.length != 1) return stopped;
    final slug = apps.keys.single;
    try {
      return await _discover({'app': slug, 'query': slug});
    } catch (_) {
      // The regular discovery function remains available for a targeted search.
      return stopped;
    }
  }

  Future<String> _discover(Json args) async {
    final app = args['app'];
    final key = app is String ? app.trim().toLowerCase() : '';
    final plugin = apps[key];
    final query = args['query'];
    if (plugin == null ||
        _blocked.contains(plugin.slug) ||
        query is! String ||
        query.trim().isEmpty ||
        query.length > 120 ||
        args.length != 2) {
      return stopped;
    }
    final result = await api.request(
      'discoverIntegrationTools',
      query: {'preferredToolkit': plugin.slug, 'query': query},
      active: () => live,
    );
    if (!live) return stopped;
    final found = <String, String>{};
    for (final tool in (result['tools'] as List).whereType<Json>()) {
      if (tool['toolkitSlug'] != plugin.slug ||
          tool['permission'] != plugin.permission ||
          tool['connectedAccountId'] != plugin.account ||
          !RegExp(r'^[A-Z0-9_]{3,180}$').hasMatch(tool['slug'] ?? '') ||
          tool['inputParameters']?['properties'] is! Map ||
          (plugin.permission == 'read_only' && tool['readOnly'] != true)) {
        continue;
      }
      final previous = _actions.entries
          .where((e) => e.value['slug'] == tool['slug'])
          .firstOrNull;
      if (previous == null && _actions.length >= 16) break;
      final alias =
          previous?.key ?? 'cortex_plugin_action_${_actions.length + 1}';
      _actions[alias] = {
        ...tool,
        'inputParameters': {'type': 'object', ...(tool['inputParameters'] as Json)},
      };
      found[alias] = tool['name'];
      if (found.length == 5) break;
    }
    return jsonEncode({
      'actions': found,
      if (found.isEmpty) 'hint': 'No matching allowed actions. Try a shorter English capability keyword. Do not claim the app is disconnected.',
    });
  }

  Future<String> _execute(
    String name,
    Plugin plugin,
    Json action,
    Json args,
  ) async {
    final detail = await api.request(
      'getIntegrationTool',
      query: {'toolSlug': action['slug']},
      active: () => live,
    );
    final tool = detail['tool'];
    if (!live ||
        tool is! Json ||
        tool['slug'] != action['slug'] ||
        tool['toolkitSlug'] != plugin.slug ||
        tool['connectedAccountId'] != plugin.account ||
        tool['permission'] != plugin.permission ||
        tool['version'] != action['version'] ||
        !_valid(tool['inputParameters'], args) ||
        (plugin.permission == 'read_only' && tool['readOnly'] != true)) {
      return stopped;
    }
    final ask = plugin.permission == 'ask' || (implicit && tool['readOnly'] != true);
    if (ask) {
      onApproval?.call(name, true);
      try {
        if (!await approve(plugin, tool, args, () => live)) {
          _blocked.add(plugin.slug);
          return 'User declined. $stopped';
        }
      } finally {
        if (live) onApproval?.call(name, false);
      }
    }
    if (!live) return stopped;
    try {
      final result = await api.request(
        'executeIntegrationTool',
        body: {
          'turnId': id,
          'toolkitSlug': plugin.slug,
          'connectedAccountId': plugin.account,
          'toolSlug': tool['slug'],
          'version': tool['version'],
          'permission': plugin.permission,
          'confirmed': ask,
          'arguments': args,
        },
        active: () => live,
      );
      if (!live) return stopped;
      if (result['success'] != true) {
        _blocked.add(plugin.slug);
        return 'Action failed. $stopped';
      }
      return jsonEncode({'success': true, 'data': result['data']});
    } catch (error) {
      _blocked.add(plugin.slug);
      if (error is PluginFailure && error.code == 'integration_daily_limit') {
        return 'Daily plugin usage limit reached. $stopped';
      }
      return 'Action outcome unknown. Check the connected app. $stopped';
    }
  }
}

dynamic _sorted(dynamic value) {
  if (value is List) return value.map(_sorted).toList();
  if (value is Json) {
    return {for (final k in value.keys.toList()..sort()) k: _sorted(value[k])};
  }
  return value;
}

// Fast preview checks. Fulcrum validates the full provider schema independently.
bool _valid(Json schema, dynamic value) {
  if (schema['enum'] is List && !(schema['enum'] as List).contains(value)) {
    return false;
  }
  if (value == null && schema['nullable'] == true) return true;
  switch (schema['type']) {
    case 'object':
      if (value is! Json) return false;
      final properties = schema['properties'] as Json? ?? {};
      for (final key in schema['required'] ?? []) {
        if (!value.containsKey(key)) return false;
      }
      return value.entries.every(
        (e) => properties.containsKey(e.key)
            ? _valid(properties[e.key], e.value)
            : schema['additionalProperties'] != false,
      );
    case 'array':
      return value is List &&
          (schema['items'] is! Json ||
              value.every((v) => _valid(schema['items'], v)));
    case 'integer':
      return value is int;
    case 'number':
      return value is num;
    case 'boolean':
      return value is bool;
    case 'string':
      return value is String;
    case 'null':
      return value == null;
    default:
      return true;
  }
}
