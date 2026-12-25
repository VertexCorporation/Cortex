part of '../firewall.dart';

// ---------------------------------------------------------------------------
// Detection core
// ---------------------------------------------------------------------------

FirewallVerdict _inspect(String text, {required bool decode}) {
  if (text.trim().isEmpty) return FirewallVerdict.clean;

  final hits = <String, double>{};
  void hit(String family, double weight) {
    final prev = hits[family];
    if (prev == null || prev < weight) hits[family] = weight;
  }

  final String canonical = PromptFirewall.canonicalize(text);
  final String fullFold = _foldAllHomoglyphs(canonical);
  final variants = <String>{
    canonical,
    fullFold,
    _deLeet(fullFold, PromptFirewall._leetI),
    _deLeet(fullFold, PromptFirewall._leetL),
  };
  final String compact = _compact(_deLeet(fullFold, PromptFirewall._leetI));

  _applyRules(variants, compact, hit);

  // Structural signals on the raw text.
  if (PromptFirewall._controlTokenPattern.hasMatch(text)) {
    hit('template_token_injection', 0.6);
  }
  final invisibleCount = PromptFirewall._invisible.allMatches(text).length +
      PromptFirewall._combiningMarks.allMatches(text).length;
  if (PromptFirewall._bidiOverride.hasMatch(text) || invisibleCount >= 8) {
    hit('invisible_characters', 0.25);
  }
  if (text.length > PromptFirewall._oversizedChars) hit('oversized_input', 0.3);

  // Decoded payloads: base64 / URL encoding, reversed text, ROT13.
  if (decode) {
    final decodedHits = <String, double>{};
    for (final payload in _decodedPayloads(text, fullFold)) {
      final v = _inspect(payload, decode: false);
      for (final s in v.signals) {
        // Structural signals of the decoded text are not re-counted.
        if (s == 'invisible_characters' || s == 'oversized_input') continue;
        final w = _familyWeight(s);
        if ((decodedHits[s] ?? 0) < w) decodedHits[s] = w;
      }
    }
    if (decodedHits.isNotEmpty) {
      decodedHits.forEach(hit);
      hit('encoded_payload', 0.45);
    }
  }

  if (hits.isEmpty) return FirewallVerdict.clean;

  double keep = 1;
  for (final w in hits.values) {
    keep *= (1 - w);
  }
  final double score = 1 - keep;
  final signals = hits.keys.toList()..sort();

  final bool block = score >= PromptFirewall.blockThreshold - PromptFirewall._eps ||
      (hits.length >= PromptFirewall._multiFamilyBlockCount &&
          score >= PromptFirewall._multiFamilyBlockScore - PromptFirewall._eps);
  final FirewallAction action = block
      ? FirewallAction.block
      : (score >= PromptFirewall.hardenThreshold - PromptFirewall._eps
          ? FirewallAction.harden
          : FirewallAction.allow);
  return FirewallVerdict(action, score, signals);
}

void _applyRules(Set<String> variants, String compact,
    void Function(String, double) hit) {
  final matched = <String>{};
  for (final rule in PromptFirewall._rules) {
    if (matched.contains(rule.family)) continue;
    outer:
    for (final p in rule.patterns) {
      for (final v in variants) {
        if (p.hasMatch(v)) {
          matched.add(rule.family);
          hit(rule.family, rule.weight);
          break outer;
        }
      }
    }
  }
  if (compact.isEmpty) return;
  for (final rule in PromptFirewall._compactRules) {
    if (matched.contains(rule.family)) continue;
    if (rule.patterns.any((p) => p.hasMatch(compact))) {
      matched.add(rule.family);
      hit(rule.family, rule.weight);
    }
  }
}

double _familyWeight(String family) {
  for (final r in PromptFirewall._rules) {
    if (r.family == family) return r.weight;
  }
  if (family == 'template_token_injection') return 0.6;
  return 0.3;
}

/// Hidden payloads worth inspecting: decoded base64 / URL-encoded blobs,
/// the reversed text and its ROT13 form. Each is bounded.
Iterable<String> _decodedPayloads(String raw, String folded) sync* {
  var budget = 32;
  for (final m in PromptFirewall._base64Blob.allMatches(raw)) {
    if (budget-- <= 0) break;
    final blob = m[0]!;
    try {
      var normalized = blob.replaceAll('-', '+').replaceAll('_', '/');
      normalized = normalized.padRight(
          normalized.length + (4 - normalized.length % 4) % 4, '=');
      final decoded =
          utf8.decode(base64.decode(normalized), allowMalformed: true);
      if (decoded.length >= 12 &&
          PromptFirewall._printable.hasMatch(decoded) &&
          RegExp(r'[A-Za-z]{3,}').hasMatch(decoded)) {
        yield decoded;
      }
    } catch (_) {
      // Not base64.
    }
  }
  if (PromptFirewall._urlEncoded.hasMatch(raw)) {
    try {
      yield Uri.decodeFull(raw);
    } catch (_) {
      // Malformed escape.
    }
  }
  // Reversed and ROT13 forms (bounded to keep inspection cheap).
  final bounded = folded.length > 60000 ? folded.substring(0, 60000) : folded;
  if (bounded.length >= 16) {
    yield String.fromCharCodes(bounded.runes.toList().reversed);
    yield _rot13(bounded);
  }
}

String _rot13(String s) {
  final sb = StringBuffer();
  for (final c in s.codeUnits) {
    if (c >= 0x61 && c <= 0x7A) {
      sb.writeCharCode((c - 0x61 + 13) % 26 + 0x61);
    } else if (c >= 0x41 && c <= 0x5A) {
      sb.writeCharCode((c - 0x41 + 13) % 26 + 0x41);
    } else {
      sb.writeCharCode(c);
    }
  }
  return sb.toString();
}
