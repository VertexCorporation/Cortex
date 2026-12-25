part of '../api.dart';

String? _extractString(dynamic value, List<String> keys) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is! Map) return null;

  for (final key in keys) {
    final direct = value[key];
    if (direct is String && direct.isNotEmpty) return direct;
    if (direct is Map) {
      final nested = _extractString(direct, keys);
      if (nested != null && nested.isNotEmpty) return nested;
    }
  }

  final delta = value['delta'];
  if (delta is Map) {
    final nested = _extractString(delta, keys);
    if (nested != null && nested.isNotEmpty) return nested;
  }

  final choices = value['choices'];
  if (choices is List && choices.isNotEmpty) {
    final first = choices.first;
    if (first is Map) {
      final nested = _extractString(first, keys);
      if (nested != null && nested.isNotEmpty) return nested;
    }
  }

  return null;
}

String? _extractTextChunk(dynamic value) {
  return _extractString(value, const [
    'text',
    'content',
    'delta',
    'output_text',
    'message',
  ]);
}

String? _extractReasoningChunk(dynamic value) {
  return _extractString(value, const [
    'text',
    'reasoning',
    'reasoning_content',
    'thinking',
    'thought',
    'content',
    'delta',
  ]);
}

bool _extractSearchActive(dynamic value, bool fallback) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.toLowerCase();
    if (['true', '1', 'yes', 'started', 'active', 'searching']
        .contains(normalized)) {
      return true;
    }
    if (['false', '0', 'no', 'finished', 'complete', 'done', 'idle']
        .contains(normalized)) {
      return false;
    }
  }
  if (value is Map) {
    for (final key in const [
      'active',
      'isActive',
      'searching',
      'started',
      'enabled',
      'value',
    ]) {
      if (value.containsKey(key)) {
        return _extractSearchActive(value[key], fallback);
      }
    }
  }
  return fallback;
}

bool _isSearchFinishedEvent(String eventName) {
  final event = eventName.toLowerCase();
  return event.contains('finish') ||
      event.contains('complete') ||
      event.contains('done') ||
      event.contains('end') ||
      event.contains('stop');
}

bool _containsWebSearchToolCall(dynamic value) {
  if (value is List) return _containsWebSearchToolCall({'tool_calls': value});
  if (value is! Map) return false;
  try {
    final map = value;
    if (map.containsKey('need_web_search')) return true;
    if (map.containsKey('tool_calls')) {
      final calls = map['tool_calls'];
      if (calls is List) {
        for (final call in calls) {
          if (call is Map) {
            final fn = call['function'];
            if (fn is Map) {
              final name = fn['name'];
              if (name is String &&
                  (name.contains('web_search') ||
                      name.contains('need_web_search'))) {
                return true;
              }
            }
          }
        }
      }
    }
    return false;
  } catch (_) {
    return false;
  }
}
