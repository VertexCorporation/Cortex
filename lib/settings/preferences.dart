import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stable storage keys. Each value is an index into a bounded list of choices.
enum Pref {
  font(3, 1),
  leading(3, 1),
  wrap,
  accent(5),
  motion,
  contrast,
  keyboard(2, 1),
  enter,
  times,
  plain,
  follow(2, 1),
  haptics(2, 1),
  tone(3, 1),
  length(3, 1),
  emoji(3, 1),
  structure(3, 1),
  energy(3, 1),
  address(3),
  replyLanguage(17),
  rate(3, 1),
  dictation(17),
  read(2, 1),
  wifi,
  confirm(2, 1),
  space(3),
  privacy,
  cortexEyes(9),
  cortexFrames(9),
  cortexHat(9),
  cortexColor(9),
  accessory(9);

  const Pref([this.count = 2, this.initial = 0]);
  final int count;
  final int initial;

  int get value => Preferences.instance[this];
  bool get enabled => value != 0;
}

const languageCodes = [
  '',
  'tr',
  'en',
  'de',
  'fr',
  'es',
  'it',
  'pt',
  'nl',
  'az',
  'ru',
  'ar',
  'hi',
  'ja',
  'zh',
  'id',
  'ko',
];
const languageNames = [
  '',
  'Türkçe',
  'English',
  'Deutsch',
  'Français',
  'Español',
  'Italiano',
  'Português',
  'Nederlands',
  'Azərbaycan',
  'Русский',
  'العربية',
  'हिन्दी',
  '日本語',
  '中文',
  'Bahasa Indonesia',
  '한국어',
];

class Preferences extends ChangeNotifier {
  Preferences._();
  static final instance = Preferences._();
  static const key = 'cortex.preferences.v1';
  final _values = <Pref, int>{};

  int? _previewAccent;
  int operator [](Pref p) =>
      (p == Pref.accent ? _previewAccent : null) ?? _values[p] ?? p.initial;

  // Preview is never serialized by another queued preference write.
  void previewAccent(int? value) {
    if (_previewAccent == value) return;
    _previewAccent = value;
    notifyListeners();
  }

  double get font => const [.9, 1.0, 1.16][Pref.font.value];
  double get leading => const [1.20, 1.38, 1.65][Pref.leading.value];
  double get rate => const [.8, 1.0, 1.2][Pref.rate.value];

  static const platform = MethodChannel('com.vertex.cortex/preferences');
  static Future<bool> onWifi() async {
    if (!Pref.wifi.enabled) return true;
    try {
      return await platform.invokeMethod<bool>('wifi') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> syncPreview({bool? enabled}) async {
    try {
      await platform.invokeMethod<void>(
        'maskPreview',
        enabled ?? Pref.privacy.enabled,
      );
    } on MissingPluginException {
      // Desktop and widget tests do not have a native recents surface.
      if (enabled != null &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android)) {
        rethrow;
      }
    } on PlatformException {
      if (enabled != null) rethrow;
      debugPrint('Could not restore task preview setting');
    }
  }

  void load(SharedPreferences prefs) {
    _values.clear();
    try {
      final data = jsonDecode(prefs.getString(key) ?? '{}');
      if (data is Map) {
        for (final p in Pref.values) {
          final stored = data[p.name];
          // Map the old lavender, pink and brown slots to nearby colors.
          final v =
              p == Pref.cortexColor &&
                  stored is int &&
                  stored >= 9 &&
                  stored <= 11
              ? const [8, 2, 3][stored - 9]
              : stored;
          if (v is int && v >= 0 && v < p.count) _values[p] = v;
        }
      }
    } on FormatException {
      // An incomplete write should never prevent application startup.
    }
    notifyListeners();
  }

  Future<void>? _writes;
  Future<void> apply(Map<Pref, int> changes) {
    final patch = Map<Pref, int>.of(changes);
    final next = (_writes ?? Future<void>.value()).then((_) async {
      final merged = {..._values, ...patch};
      for (final e in merged.entries) {
        RangeError.checkValueInInterval(e.value, 0, e.key.count - 1);
      }
      final prefs = await SharedPreferences.getInstance();
      final mask = patch[Pref.privacy];
      if (mask != null) await syncPreview(enabled: mask == 1);
      try {
        final ok = await prefs.setString(
          key,
          jsonEncode({for (final e in merged.entries) e.key.name: e.value}),
        );
        if (!ok) throw StateError('Preferences write failed');
      } catch (_) {
        if (mask != null) await syncPreview();
        rethrow;
      }
      _values.addAll(patch);
      notifyListeners();
    });
    final tail = next.catchError((Object _) {});
    _writes = tail;
    tail.whenComplete(() {
      if (identical(_writes, tail)) _writes = null;
    });
    return next;
  }

  // Only allowlisted phrases enter model context. Never interpolate stored
  // free text. Neutral choices preserve the original request byte for byte.
  String get instruction {
    final language = languageNames[Pref.replyLanguage.value];
    final parts = [
      const [
        'Use formal wording.',
        '',
        'Use a warm conversational tone.',
      ][Pref.tone.value],
      const [
        'Be concise.',
        '',
        'Give a detailed explanation.',
      ][Pref.length.value],
      const [
        'Do not use emojis.',
        '',
        'Use emojis where appropriate.',
      ][Pref.emoji.value],
      const [
        'Prefer paragraphs.',
        '',
        'Prefer headings and lists.',
      ][Pref.structure.value],
      const ['Use a calm tone.', '', 'Be enthusiastic.'][Pref.energy.value],
      const [
        '',
        'Use informal second-person address.',
        'Use polite second-person address.',
      ][Pref.address.value],
      if (language.isNotEmpty)
        'Default to $language unless the user requests another language.',
    ];
    return parts.where((v) => v.isNotEmpty).join(' ');
  }

  static Color accent(Color fallback, int index, bool dark) => [
    fallback,
    dark ? const Color(0xffa3b8ff) : const Color(0xff3756b2),
    dark ? const Color(0xff90daba) : const Color(0xff057557),
    dark ? const Color(0xffe3a5ec) : const Color(0xff923398),
    dark ? const Color(0xffffb080) : const Color(0xffad4720),
  ][index];

  static String copyText(String text) {
    if (!Pref.plain.enabled) return text;
    final result = <String>[];
    var code = false;
    for (var line in text.split('\n')) {
      if (line.trimLeft().startsWith('```')) {
        code = !code;
        continue;
      }
      if (!code) {
        line = line
            .replaceFirst(RegExp(r'^\s{0,3}(?:#{1,6}|>|[-*+])\s+'), '')
            .replaceAllMapped(
              RegExp(r'!?\[([^\]]*)\]\(([^)]+)\)'),
              (m) => m[1]!.isEmpty ? m[2]! : m[1]!,
            )
            .replaceAllMapped(RegExp(r'(\*\*|__|~~|`)(.+?)\1'), (m) => m[2]!)
            .replaceAllMapped(
              RegExp(r'(^|\s)([*_])(\S(?:.*?\S)?)\2(?=\s|[.,!?]|$)'),
              (m) => m[1]! + m[3]!,
            );
      }
      result.add(line);
    }
    return result.join('\n');
  }
}

abstract final class CortexHaptics {
  static Future<void> _run(Future<void> Function() action) =>
      Pref.haptics.enabled ? action() : Future<void>.value();
  static Future<void> lightImpact() => _run(HapticFeedback.lightImpact);
  static Future<void> mediumImpact() => _run(HapticFeedback.mediumImpact);
  static Future<void> heavyImpact() => _run(HapticFeedback.heavyImpact);
  static Future<void> selectionClick() => _run(HapticFeedback.selectionClick);
}

class PreferenceScope extends InheritedNotifier<Preferences> {
  const PreferenceScope({
    super.key,
    required super.notifier,
    required super.child,
  });
  static void watch(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<PreferenceScope>();
  }
}

class MessageClock extends StatelessWidget {
  const MessageClock(this.time, {super.key});
  final int time;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(time))
          .format(context),
      style: Theme.of(context).textTheme.labelSmall,
    ),
  );
}
