import 'dart:convert';

/// Stored in the existing toolSteps column. No arguments, account IDs,
/// model prompts or tool responses belong in this presentation record.
enum ActivityState { running, approval, done, denied, failed, uncertain }

class ChatActivity {
  const ChatActivity(this.name, this.state, {this.id = '', this.offset = 0});

  final int offset;
  final String id;
  final String name;
  final ActivityState state;

  String encode() => 'step:${jsonEncode([id, name, state.name, offset])}';

  static ChatActivity decode(String value, {bool active = false}) {
    if (value.startsWith('step:')) {
      try {
        final data = jsonDecode(value.substring(5));
        if (data case [String id, String name, String state, int offset]) {
          for (final status in ActivityState.values) {
            if (status.name == state) {
              return ChatActivity(name, status, id: id, offset: offset);
            }
          }
        }
      } on FormatException {
        // A malformed stored event should not prevent opening a conversation.
      }
      return const ChatActivity('tool', ActivityState.failed);
    }
    return ChatActivity(
      value,
      active ? ActivityState.running : ActivityState.done,
    );
  }

  static ActivityState result(String name, String output) {
    if (output.startsWith('User declined.')) return ActivityState.denied;
    if (output.startsWith('Action outcome unknown.')) {
      return ActivityState.uncertain;
    }
    if (name.startsWith('cortex_plugin_')) {
      try {
        final data = jsonDecode(output);
        if (data is Map &&
            (data['success'] == true ||
                (data['actions'] is Map &&
                    (data['actions'] as Map).isNotEmpty))) {
          return ActivityState.done;
        }
      } on FormatException {
        // Provider failures are returned as plain model-facing messages.
      }
      return ActivityState.failed;
    }
    return output.trim().isEmpty ||
            RegExp(
              r'^(Error\b|Tool not found|Server execution failed|Document .*failed|Failed to|Exception:)',
              caseSensitive: false,
            ).hasMatch(output)
        ? ActivityState.failed
        : ActivityState.done;
  }
}
