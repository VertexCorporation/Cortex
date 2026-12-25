import 'patterns.dart';

part 'streaming/tables.dart';

/// Provisional streaming layer for the markdown/LaTeX parser.
///
/// The finalized patterns in [RegexPatterns] all REQUIRE the closing
/// delimiter, so while tokens are still arriving a message briefly exposes
/// raw syntax — `**hello`, `\(...`, `\[…`, an open ``` fence, a forming
/// `| Model | Context` table row — until the model emits the closing half.
/// [parseText] calls
/// [closeStreamingDelimiters] while a message is still streaming
/// (`isFinished == false`) to fix the visual half of that problem WITHOUT
/// touching the finalized rules: it only ever ADDS the missing closing
/// structure to the current text — a paired delimiter's closer, and for a
/// forming table the separator row it still lacks — and the unchanged
/// parser then renders the unfinished construct immediately.
///
/// Safety contract:
///  * The finalized patterns are used verbatim — both to pair completed
///    constructs (masking) and to validate every synthesis. A closer is
///    kept only if it creates a new complete match under the finalized rule
///    for that construct, so provisional rendering can never invent a
///    construct the finalized parser would refuse.
///  * Bounds: single-line constructs (`\(`, inline code, links) close at the
///    end of their line; display/emphasis constructs (`\[`, `$$`, `**`,
///    `***`, `*`, `~~`) close at the end of their paragraph; an open fence
///    closes at the end of the text. An abandoned opener therefore can never
///    swallow unrelated following content.
///  * Closer-candidate rule: if the claimed region already contains a
///    possible closer (e.g. the mid-line `\]` in `\[x\] trailing text`),
///    nothing is synthesized — the model already spent that delimiter and
///    the finalized (literal) verdict stands.
///  * Code precedence: completed code fences, code spans, display math
///    blocks, thinking blocks and widget markers are masked out before
///    openers are scanned, and an unclosed fence/code-span/math/link claims
///    its whole body so no other construct is completed inside it. Escaped
///    delimiters (`\$`, `\\(`) never open — every opener pattern mirrors
///    the lookaround context of its finalized regex exactly.
///  * Emphasis (bold/italic/strikethrough) re-processes its content through
///    the inline pipeline, so candidates inside it stay live: candidates are
///    completed rightmost-first, which yields the natural nesting
///    `**bold \(math` → `**bold \(math\)**`.
///  * Tables: a finalized table needs its separator row before it can
///    match, so a streaming `| Model | Context` would expose raw pipes
///    until `| --- | --- |` arrives. The provisional layer gives a chain of
///    pipe-led lines that reaches the streaming frontier exactly the
///    structure the finalized parser requires — a separator row after the
///    header line plus, when the last row is still open, its closing pipe —
///    and keeps the synthesis only when [RegexPatterns.table] itself
///    accepts it. Columns are inferred from the UNESCAPED pipe structure
///    (`\|` is content), completed code/math/fence regions can never open a
///    row, the chain stops at the first blank or prose line, and once the
///    real separator arrives the synthesis is a byte-identical no-op that
///    hands off to the finalized parser. A one-cell row (`|x|`, `| Foo |`)
///    stays literal: alone it is indistinguishable from math or prose.
///  * The function is pure and never throws; [parseText] additionally
///    guards the call. Once the real closer arrives the synthesized one is
///    simply not needed anymore, so the handoff to the finalized parser is
///    seamless — closed constructs are byte-identical no-ops.
const int _maxInsertions = 6;

/// A dangling (not yet closed) paired construct found at the streaming
/// frontier.
class _Dangling {
  final String key;
  final int start; // opener start offset
  final int bodyStart; // offset just past the opener
  final int bound; // offset where the closer is synthesized
  final int openerLength;
  final String closer; // text inserted at [bound]
  final bool claimsBody; // body is exclusive content (math/code/link)
  final bool trimBeforeInsert; // drop invisible trailing spaces/tabs first
  final RegExp full; // the finalized regex that must gain a new match

  const _Dangling({
    required this.key,
    required this.start,
    required this.bodyStart,
    required this.bound,
    required this.openerLength,
    required this.closer,
    required this.claimsBody,
    required this.trimBeforeInsert,
    required this.full,
  });
}

enum _BoundKind { line, paragraph }

/// Widget markers are atomic block protocol — nothing inside them is
/// markdown.
final RegExp _widgetMarker = RegExp(
    r'<<<WIDGET:[A-Za-z0-9_-]+>>>[\s\S]*?<<<END>>>',
    caseSensitive: false);

/// Blank line — the paragraph boundary for display-level constructs.
final RegExp _blankLine = RegExp(r'\r?\n[ \t]*\r?\n');

/// Any line terminator — the boundary of single-line constructs.
final RegExp _lineEnd = RegExp(r'[\r\n]');

/// One line at a time, for the fence state machine.
final RegExp _anyLine = RegExp(r'^.*$', multiLine: true);
final RegExp _fenceLine = RegExp(r'^[ \t]*(`{3,})([^\r\n]*)$');

// Openers. Each mirrors the lookaround context of the finalized regex it
// feeds, so a synthesized closer can only ever complete a construct the
// finalized parser would itself have accepted.
final RegExp _displayBracketOpen = RegExp(r'^[ \t]*\\\[', multiLine: true);
final RegExp _displayDollarOpen = RegExp(r'(?<![\\$])\$\$(?!\$)');
final RegExp _parenOpen = RegExp(r'(?<!\\)\\\(');
final RegExp _codeOpen = RegExp(r'(?<!`)`(?!`)');
final RegExp _boldItalicOpen = RegExp(r'\*\*\*(?!\s)|___(?!\s)');
final RegExp _boldOpen = RegExp(r'\*\*(?!\s)|__(?!\s)');
final RegExp _strikeOpen = RegExp(r'~~(?!\s)');
final RegExp _italicOpen =
    RegExp(r'(?<![\w*_$])\*(?![\s*])|(?<![\w_])_(?![\s_])');
final RegExp _linkOpen = RegExp(r'(?<!\\)\[[^\]\r\n]+\]\(');

// Closer candidates: when one of these already sits inside a dangling
// opener's claim, nothing is synthesized (e.g. the mid-line `\]` in
// `\[x\] trailing text` must stay literal exactly as the finalized parser
// renders it).
final RegExp _bracketCloseHint = RegExp(r'\\]');
final RegExp _dollarCloseHint = RegExp(r'\$\$');
final RegExp _parenCloseHint = RegExp(r'\\\)');
final RegExp _linkCloseHint = RegExp(r'\)');

/// Per-construct synthesis recipe.
class _InlineSpec {
  final String key;
  final RegExp open;
  final RegExp full;
  final _BoundKind bound;
  final bool claimsBody;
  final RegExp? closeHint;
  final String Function(String openerText) closerOf;
  final bool Function(String body)? extraGuard;

  const _InlineSpec({
    required this.key,
    required this.open,
    required this.full,
    required this.bound,
    required this.claimsBody,
    required this.closeHint,
    required this.closerOf,
    this.extraGuard,
  });
}

final List<_InlineSpec> _inlineSpecs = [
  // Math and code claim their bodies exclusively.
  _InlineSpec(
    key: 'displayBracket',
    open: _displayBracketOpen,
    full: RegexPatterns.displayMathBracket,
    bound: _BoundKind.paragraph,
    claimsBody: true,
    closeHint: _bracketCloseHint,
    closerOf: (_) => r'\]',
  ),
  _InlineSpec(
    key: 'displayDollar',
    open: _displayDollarOpen,
    full: RegexPatterns.displayMath,
    bound: _BoundKind.paragraph,
    claimsBody: true,
    closeHint: _dollarCloseHint,
    closerOf: (_) => r'$$',
  ),
  _InlineSpec(
    key: 'paren',
    open: _parenOpen,
    full: RegexPatterns.inlineMathParen,
    bound: _BoundKind.line,
    claimsBody: true,
    closeHint: _parenCloseHint,
    closerOf: (_) => r'\)',
  ),
  _InlineSpec(
    key: 'codeSpan',
    open: _codeOpen,
    full: RegexPatterns.inlineCode,
    bound: _BoundKind.line,
    claimsBody: true,
    // A later backtick inside the claim is itself the closer candidate.
    closeHint: null,
    closerOf: (_) => '`',
  ),
  _InlineSpec(
    key: 'link',
    open: _linkOpen,
    full: RegexPatterns.link,
    bound: _BoundKind.line,
    claimsBody: true,
    closeHint: _linkCloseHint,
    closerOf: (_) => ')',
    // Only complete URL-shaped targets: a streamed link target never
    // contains spaces or a bare `)`. Prose like "see [note](see chapter 3"
    // is left entirely alone.
    extraGuard: (body) =>
        !body.contains(' ') &&
        !body.contains('\t') &&
        !body.contains(')'),
  ),
  // Emphasis re-processes its content through the inline pipeline, so its
  // body stays open for inner candidates (rightmost-first ordering). The
  // guards reject marker-only bodies (`****`, `***` …) — those are
  // horizontal-rule-shaped or undecided input and must keep rendering
  // exactly as the finalized parser does.
  _InlineSpec(
    key: 'boldItalic',
    open: _boldItalicOpen,
    full: RegexPatterns.boldItalic,
    bound: _BoundKind.paragraph,
    claimsBody: false,
    closeHint: null,
    closerOf: (opener) => opener,
    extraGuard: (body) => RegExp(r'[^\s*_]').hasMatch(body),
  ),
  _InlineSpec(
    key: 'bold',
    open: _boldOpen,
    full: RegexPatterns.bold,
    bound: _BoundKind.paragraph,
    claimsBody: false,
    closeHint: null,
    closerOf: (opener) => opener,
    extraGuard: (body) => RegExp(r'[^\s*_]').hasMatch(body),
  ),
  _InlineSpec(
    key: 'strikethrough',
    open: _strikeOpen,
    full: RegexPatterns.strikethrough,
    bound: _BoundKind.paragraph,
    claimsBody: false,
    closeHint: null,
    closerOf: (opener) => opener,
    extraGuard: (body) => RegExp(r'[^\s~]').hasMatch(body),
  ),
  _InlineSpec(
    key: 'italic',
    open: _italicOpen,
    full: RegexPatterns.italic,
    bound: _BoundKind.paragraph,
    claimsBody: false,
    closeHint: null,
    closerOf: (opener) => opener,
    extraGuard: (body) => RegExp(r'[^\s*_]').hasMatch(body),
  ),
];

/// Completes the trailing, still-open paired constructs of a streaming
/// message so the finalized parser can render them immediately. See the
/// library comment for the full safety contract. Never throws.
String closeStreamingDelimiters(String text) {
  if (text.isEmpty) return text;
  var out = text;
  final exhausted = <String>{};
  for (var i = 0; i < _maxInsertions; i++) {
    final next = _closeRightmostDangling(out, exhausted);
    if (next == null) break;
    out = next;
  }
  // Tables synthesize after the paired delimiters so inline closers (a
  // bold `**`, a `\)`) land INSIDE the forming cells, exactly where the
  // finalized cell pipeline expects them.
  return _completeStreamingTables(out);
}

/// Finds the rightmost dangling construct that is safe to close, appends
/// its closer and returns the result. A construct whose synthesis fails
/// validation (the finalized regex refuses it — e.g. a `$$` body ending in
/// a backslash) is marked exhausted and the next candidate is tried.
String? _closeRightmostDangling(String text, Set<String> exhausted) {
  while (true) {
    final masked = _maskCompleted(text);
    final candidates = <_Dangling>[];
    if (!exhausted.contains('fence')) {
      _collectFence(text, masked, candidates);
    }
    for (final spec in _inlineSpecs) {
      if (exhausted.contains(spec.key)) continue;
      _collectInline(text, masked, spec, candidates);
    }
    if (candidates.isEmpty) return null;
    final kept = _suppressShadowed(candidates);
    if (kept.isEmpty) return null;
    final pick = _rightmost(kept);
    final synthesized = _insertCloser(text, pick);
    if (pick.full.allMatches(synthesized).length >
        pick.full.allMatches(text).length) {
      return synthesized;
    }
    exhausted.add(pick.key);
  }
}

/// Replaces every construct the finalized parser considers COMPLETE with
/// same-length NUL runs, so opener scanning never fires inside code fences,
/// code spans, closed math blocks, thinking blocks or widget markers, and
/// never re-fires for already-paired delimiters. Positions in the masked
/// string map 1:1 to the original text.
String _maskCompleted(String text) {
  var masked = text;
  masked = _maskAll(masked, RegexPatterns.thinking);
  masked = _maskAll(masked, RegexPatterns.codeBlock);
  masked = _maskAll(masked, RegexPatterns.displayMathBracket);
  masked = _maskAll(masked, _widgetMarker);
  masked = _maskAll(masked, RegexPatterns.combinedInlinePattern);
  return masked;
}

String _maskAll(String text, RegExp pattern) {
  if (!pattern.hasMatch(text)) return text;
  return text.replaceAllMapped(
      pattern, (m) => '\u0000' * (m.end - m.start));
}

// --- Provisional streaming tables -----------------------------------------

/// A line that begins (after optional indentation) with an UNESCAPED pipe —
/// the finalized table grammar's shape for header and body rows. A leading
/// backslash fails this, so `\|` never opens a row.
final RegExp _tableRowOpen = RegExp(r'^[ \t]*\|');

/// A finished separator row, mirroring the finalized separator exactly:
/// leading pipe, then one or more `-`/`:` cells, each ending with a pipe.
/// When such a line exists the table belongs to the finalized parser and
/// the provisional layer must be a byte-identical no-op.
final RegExp _tableSeparatorLine =
    RegExp(r'^[ \t]*\|(?:[ \t]*:?-+:?[ \t]*\|)+[ \t]*$');

/// The frontier line could be a separator row still being typed (`| ---`,
/// `|---|`). Rendering its dashes as data would be wrong, and the shape
/// decides nothing until it is finished — wait for the next token.
final RegExp _tableSeparatorLike = RegExp(r'^[ \t]*\|[ \t:|-]*$');

/// Fenced code blocks: a small line-level state machine using the finalized
/// fence rules (opener = a line of 3+ backticks plus optional info string;
/// closer = a line of EXACTLY the opener's backtick run). Only a fence that
/// is still open at the end of the text, with at least one body line, is
/// dangling; everything after its opener line is code content.
void _collectFence(String text, String masked, List<_Dangling> out) {
  var inFence = false;
  String? run;
  int openerStart = -1;
  int openerEnd = -1;
  var hasBody = false;
  for (final line in _anyLine.allMatches(masked)) {
    final content = line.group(0)!;
    if (inFence) {
      // Closer line = optional spaces/tabs, the opener's exact backtick run,
      // optional spaces/tabs — which for a single line is simply this:
      if (content.trim() == run) {
        inFence = false;
        run = null;
      }
      continue;
    }
    final m = _fenceLine.firstMatch(content);
    if (m == null) continue;
    inFence = true;
    run = m.group(1);
    openerStart = line.start;
    openerEnd = line.end;
    hasBody = text.length > openerEnd &&
        text.substring(openerEnd).trim().isNotEmpty;
  }
  if (inFence && run != null && hasBody) {
    out.add(_Dangling(
      key: 'fence',
      start: openerStart,
      bodyStart: openerEnd,
      bound: text.length,
      openerLength: run.length,
      closer: '\n$run',
      claimsBody: true,
      // Code content is verbatim: never trim inside a fence body.
      trimBeforeInsert: false,
      full: RegexPatterns.codeBlock,
    ));
  }
}

void _collectInline(
    String text, String masked, _InlineSpec spec, List<_Dangling> out) {
  for (final m in spec.open.allMatches(masked)) {
    final bound = _boundFor(text, m.end, spec.bound);
    if (bound <= m.end) continue; // no room for a body
    final body = text.substring(m.end, bound);
    if (body.trim().isEmpty) continue;
    final hint = spec.closeHint ?? RegExp(RegExp.escape(m.group(0)!));
    if (hint.hasMatch(masked.substring(m.end, bound))) continue;
    if (spec.extraGuard != null && !spec.extraGuard!(body)) continue;
    out.add(_Dangling(
      key: spec.key,
      start: m.start,
      bodyStart: m.end,
      bound: bound,
      openerLength: m.end - m.start,
      closer: spec.closerOf(m.group(0)!),
      claimsBody: spec.claimsBody,
      trimBeforeInsert: true,
      full: spec.full,
    ));
  }
}

int _boundFor(String text, int from, _BoundKind kind) {
  final matches =
      (kind == _BoundKind.line ? _lineEnd : _blankLine).allMatches(text, from);
  return matches.isEmpty ? text.length : matches.first.start;
}

/// Walks candidates left to right; a claiming candidate (math/code/link)
/// makes its whole body off-limits to later ones, mirroring the finalized
/// precedence: the construct that starts first claims the text.
List<_Dangling> _suppressShadowed(List<_Dangling> candidates) {
  final sorted = [...candidates]..sort((a, b) => a.start - b.start);
  final kept = <_Dangling>[];
  final zones = <List<int>>[];
  for (final c in sorted) {
    var shadowed = false;
    for (final z in zones) {
      if (c.start > z[0] && c.start < z[1]) {
        shadowed = true;
        break;
      }
    }
    if (shadowed) continue;
    kept.add(c);
    if (c.claimsBody) zones.add([c.start, c.bound]);
  }
  return kept;
}

/// Rightmost candidate wins (the most recently opened construct closes
/// first, which nests naturally inside enclosing emphasis); ties at the
/// same offset prefer the longer opener (`***` over `**` over `*`).
_Dangling _rightmost(List<_Dangling> kept) {
  var pick = kept.first;
  for (final c in kept) {
    if (c.start > pick.start ||
        (c.start == pick.start && c.openerLength > pick.openerLength)) {
      pick = c;
    }
  }
  return pick;
}

String _insertCloser(String text, _Dangling c) {
  var cut = c.bound;
  if (c.trimBeforeInsert) {
    // Only invisible end-of-line spaces/tabs — needed so closers with a
    // `(?<!\s)` lookbehind can match.
    while (cut > c.bodyStart &&
        (text.codeUnitAt(cut - 1) == 0x20 ||
            text.codeUnitAt(cut - 1) == 0x09)) {
      cut--;
    }
  }
  return text.substring(0, cut) + c.closer + text.substring(c.bound);
}
