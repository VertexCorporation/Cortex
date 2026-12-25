import '../../messages/messages.dart';
import '../firewall.dart';

bool isMemoryWorthy(String text) {
  if (text.length < 4 || text.length > 500) return false;
  final lower = text.toLowerCase();

  // English indicators
  if (lower.contains("i am") ||
      lower.contains("i'm") ||
      lower.contains("i like") ||
      lower.contains("i love") ||
      lower.contains("i hate") ||
      lower.contains("my name") ||
      lower.contains("my favorite") ||
      lower.contains("call me") ||
      lower.contains("i prefer") ||
      lower.contains("i have") ||
      lower.contains("my ") ||
      lower.contains("about me")) {
    return true;
  }

  // Turkish indicators
  if (lower.contains("benim") ||
      lower.contains(" adım") ||
      lower.contains("bana ") ||
      lower.contains("severim") ||
      lower.contains("nefret") ||
      lower.contains("favori") ||
      lower.contains("yaşındayım") ||
      lower.contains("hoşlanırım") ||
      lower.contains("ben ") ||
      lower.contains("yapmayı") ||
      lower.contains("olmayı")) {
    return true;
  }

  return false;
}

/// Up to [PromptFirewall.multiTurnWindow] - 1 user turns preceding the
/// one being sent (oldest first), for split-attack detection.
List<String> recentUserTurnsBefore(List<Message> messages, String current) {
  const keep = PromptFirewall.multiTurnWindow - 1;
  final turns = <String>[];
  var lastUserTurn = true;
  // Stop when the window is full, even in a very long conversation.
  for (final message in messages.reversed) {
    if (!message.isUserMessage) continue;
    final trimmed = message.text.trim();
    if (trimmed.isEmpty) continue;
    if (lastUserTurn) {
      lastUserTurn = false;
      if (trimmed == current.trim()) continue;
    }
    turns.add(message.text);
    if (turns.length == keep) break;
  }
  return turns.reversed.toList();
}
