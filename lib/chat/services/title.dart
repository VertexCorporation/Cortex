import 'package:flutter/widgets.dart';

/// Keep the provisional value byte-for-byte identical to the SQLite title
/// so the later conditional rename succeeds, including at a word boundary.
String initialChatTitle(String message) {
  final title = message.trim().characters.take(32).toString().trimRight();
  return title.isEmpty ? '📁' : title;
}

String generatedChatTitle(String response) => response
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ')
    .characters
    .take(40)
    .toString()
    .trimRight();
