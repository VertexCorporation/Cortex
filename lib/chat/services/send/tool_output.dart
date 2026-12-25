import 'dart:convert';

/// Keep inline widget markup out of the context sent to the model.
/// Plain tool output, including malformed JSON, stays byte-for-byte intact.
({String contextText, String? marker}) parseToolOutput(String result) {
  String? widgetType;
  Map<String, dynamic>? widgetData;
  String summary = '';
  try {
    if (result.trimLeft().startsWith('{')) {
      final json = jsonDecode(result);
      if (json is Map && json.containsKey('widget')) {
        widgetType = json['widget'];
        widgetData = json['data'];
        summary = json['summary'].toString();
      }
    }
  } catch (_) {
    // Preserve the legacy partial-widget fallback if only data was invalid.
  }
  if (widgetType == null) return (contextText: result, marker: null);
  return (
    contextText: summary,
    marker: '<<<WIDGET:$widgetType>>>${jsonEncode(widgetData)}<<<END>>>',
  );
}
