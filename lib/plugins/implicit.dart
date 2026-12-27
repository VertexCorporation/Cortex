import 'model.dart';

/// Only bind capabilities named in this user turn. No history or tool output.
List<Plugin> matchingApps(String text, Iterable<Plugin> installed) {
  final input = text.toLowerCase().replaceAll('\u0307', '');
  final mail = RegExp(r'\b(inbox|emails?|e-?posta|gelen kutu|mailler|postalar)').hasMatch(input);
  final calendar = RegExp(r'\b(calendar|takvim)').hasMatch(input);
  final allowed = installed.where((p) => p.connected && p.permission != 'off');
  final named = allowed.where((p) => [p.name, p.slug].any((label) {
    final key = label.trim().toLowerCase();
    if (key.length < 2) return false;
    return RegExp('(?:^|[^a-z0-9@./])${RegExp.escape(key)}(?=\$|[^a-z0-9]|im[eia]?\\b|den\\b|dan\\b)').hasMatch(input);
  })).toList();
  if (named.isNotEmpty) return named;
  final candidates = allowed.where((p) =>
      (mail && const {'gmail', 'outlook'}.contains(p.slug)) ||
      (calendar && const {'googlecalendar', 'google_calendar', 'outlook'}.contains(p.slug))).toList();
  return candidates.length == 1 ? candidates : [];
}
