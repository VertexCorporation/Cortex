import 'package:cortex/chat/messages/codeblocks.dart';
import 'package:cortex/chat/messages/markdown/inline.dart';
import 'package:cortex/chat/messages/markdown/parser.dart';
import 'package:cortex/chat/messages/markdown/patterns.dart';
import 'package:cortex/chat/messages/markdown/utils.dart';
import 'package:cortex/fog.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

part 'latex_rendering/pipeline.dart';
part 'latex_rendering/math_widgets.dart';
part 'latex_rendering/streaming.dart';


void main() {
  group('LaTeX delimiters (patterns)', () {
    test('matches inline math and captures the source between the dollars',
        () {
      final match = RegexPatterns.inlineMath.firstMatch(r'Euler: $e^{i\pi}+1=0$!');
      expect(match, isNotNull);
      expect(match!.group(1), r'e^{i\pi}+1=0');
    });

    test('matches display math, including multi-line blocks', () {
      final match = RegexPatterns.displayMath
          .firstMatch('\$\$\n\\begin{matrix}a&b\\\\c&d\\end{matrix}\n\$\$');
      expect(match, isNotNull);
      expect(match!.group(1),
          '\n\\begin{matrix}a&b\\\\c&d\\end{matrix}\n');
    });

    test('prefers displayMath over inlineMath at the same position', () {
      final match =
          RegexPatterns.combinedInlinePattern.firstMatch(r'$$x^2$$');
      expect(match, isNotNull);
      expect(match!.namedGroup('displayMath'), isNotNull);
      expect(match.namedGroup('inlineMath'), isNull);
    });

    test('keeps code spans in front of math (code wins the scan order)', () {
      final match = RegexPatterns.combinedInlinePattern.firstMatch(r'`$x$`');
      expect(match, isNotNull);
      expect(match!.namedGroup('inlineCode'), isNotNull);
      expect(match.namedGroup('inlineMath'), isNull);
      expect(match.namedGroup('displayMath'), isNull);
    });

    test('never pairs currency prose as math', () {
      expect(RegexPatterns.inlineMath.hasMatch('costs \$5 and \$10 today'),
          isFalse);
      expect(RegexPatterns.inlineMath.hasMatch('price: \$9.99'), isFalse);
    });

    test('rejects dollars with whitespace just inside the delimiters', () {
      expect(RegexPatterns.inlineMath.hasMatch(r'not math: $ x $'), isFalse);
      expect(RegexPatterns.inlineMath.hasMatch('\$\n\n\$'), isFalse);
    });

    test(r'keeps escaped \$ literal and never opens a span with it', () {
      expect(RegexPatterns.inlineMath.hasMatch(r'\$x\$'), isFalse);
      expect(RegexPatterns.displayMath.hasMatch(r'\$\$x\$\$'), isFalse);
    });

    test('stays literal while a streamed equation is still open', () {
      // Streaming: the closing delimiter has not arrived yet.
      expect(RegexPatterns.displayMath.hasMatch('partial so far: \$\$x+y'),
          isFalse);
      expect(RegexPatterns.inlineMath.hasMatch('partial so far: \$x+y'),
          isFalse);
      // …and it snaps into math the moment it closes.
      expect(RegexPatterns.displayMath.hasMatch(r'done: $$x+y$$'), isTrue);
      expect(RegexPatterns.inlineMath.hasMatch(r'done: $x+y$'), isTrue);
    });

    test('never treats triple dollars as math', () {
      expect(RegexPatterns.displayMath.hasMatch(r'\$\$\$x\$\$\$'), isFalse);
      expect(RegexPatterns.displayMath.hasMatch('\$\$\$x\$\$\$'), isFalse);
    });
  });

  group('LaTeX in the inline pipeline', () {
    // Math spans may sit at the top level (plain paragraphs) or nested
    // inside styled segments (bold re-processes its content), so walk the
    // span tree instead of only checking the root list.
    bool hasMath(List<InlineSpan> spans) => spans.any((span) {
          if (span is WidgetSpan) return span.child is SafeMathTex;
          if (span is TextSpan && span.children != null) {
            return hasMath(span.children!);
          }
          return false;
        });

    Future<List<InlineSpan>> parse(
        WidgetTester tester, String text) async {
      var spans = <InlineSpan>[];
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) {
            spans = processInlineElements(
                context, text, RegexPatterns.inlinePatterns, 16);
            return const SizedBox.shrink();
          },
        ),
      ));
      return spans;
    }

    testWidgets('renders inline math as a SafeMathTex widget span',
        (tester) async {
      final spans = await parse(tester, r'So we get $\alpha+\beta$ here.');

      expect(hasMath(spans), isTrue);
      final math = spans
          .whereType<WidgetSpan>()
          .map((s) => s.child as SafeMathTex)
          .single;
      expect(math.latex, r'\alpha+\beta');
      expect(math.display, isFalse);
    });

    testWidgets('renders display math as a block-level (display) SafeMathTex',
        (tester) async {
      final spans = await parse(tester, r'$$\int_0^1 x\,dx$$');

      final math = spans
          .whereType<WidgetSpan>()
          .map((s) => s.child as SafeMathTex)
          .single;
      expect(math.latex, r'\int_0^1 x\,dx');
      expect(math.display, isTrue);
    });

    testWidgets('renders math inside bold text too', (tester) async {
      final spans = await parse(tester, r'**$x^2$**');

      // Bold re-processes its content through the same inline pipeline, so
      // the math must survive inside the styled segment.
      expect(hasMath(spans), isTrue);
    });

    testWidgets('leaves escaped dollars as literal text', (tester) async {
      final spans = await parse(tester, r'The price is \$100 flat.');
      expect(hasMath(spans), isFalse);
    });

    testWidgets('leaves currency prose as literal text', (tester) async {
      final spans = await parse(tester, 'It costs \$5 or \$10.');
      expect(hasMath(spans), isFalse);
    });

    testWidgets('does not pair an unclosed streamed equation', (tester) async {
      final spans = await parse(tester, 'Streaming: \$\$x^2 + \\frac{1}{2}');
      expect(hasMath(spans), isFalse);
    });

    testWidgets('protects dollars inside inline code spans', (tester) async {
      final spans = await parse(tester, 'Run `\$x\$` in bash.');
      expect(hasMath(spans), isFalse);
    });
  });

  group(r'TeX delimiters \(...\) and \[...\] in the full pipeline', () {

    testWidgets('renders \\(...\\) as inline math', (tester) async {
      final math = collectMath(
          await parseFull(tester, r'Euler: \(e^{i\pi} + 1 = 0\)!'));
      expect(math, hasLength(1));
      expect(math.first.latex, r'e^{i\pi} + 1 = 0');
      expect(math.first.display, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders \\[...\\] as a display block', (tester) async {
      final math =
          collectMath(await parseFull(tester, '\\[\nE = mc^2\n\\]'));
      expect(math, hasLength(1));
      expect(math.first.latex, 'E = mc^2');
      expect(math.first.display, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders the quadratic formula block', (tester) async {
      const text =
          'Roots:\n\\[\nx = \\frac{-b \\pm \\sqrt{b^2-4ac}}{2a}\n\\]\n';
      final math = collectMath(await parseFull(tester, text));
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, r'x = \frac{-b \pm \sqrt{b^2-4ac}}{2a}');
    });

    testWidgets('renders a pmatrix display block', (tester) async {
      const text =
          '\\[\n\\begin{pmatrix} 1 & 2 \\\\ 3 & 4 \\end{pmatrix}\n\\]';
      final math = collectMath(await parseFull(tester, text));
      expect(math, hasLength(1));
      expect(
          math.first.latex, r'\begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix}');
    });

    testWidgets('renders \\(...\\) inside bold text', (tester) async {
      final math =
          collectMath(await parseFull(tester, r'**Weight \(m\) matters**'));
      expect(math, hasLength(1));
      expect(math.first.latex, 'm');
    });

    testWidgets('renders the full five-section Greek-letter sample',
        (tester) async {
      const sample = '''
### 1. Temel Yunan harfleri

\\[
\\alpha, \\beta, \\gamma, \\delta, \\epsilon, \\varepsilon, \\zeta, \\eta, \\theta, \\iota, \\kappa, \\lambda, \\mu, \\nu, \\xi, \\omicron, \\pi, \\rho, \\sigma, \\tau, \\upsilon, \\phi, \\varphi, \\chi, \\psi, \\omega, \\Gamma, \\Delta, \\Theta, \\Lambda, \\Xi, \\Pi, \\Sigma, \\Upsilon, \\Phi, \\Psi, \\Omega
\\]

### 2. Matematiksel işlemler

\\[
\\sum_{i=1}^{n} i^{2} = \\frac{n(n+1)(2n+1)}{6}
\\]

\\[
\\prod_{i=1}^{n} i = n!
\\]

\\[
\\int_{0}^{\\infty} e^{-x^{2}}\\,dx = \\frac{\\sqrt{\\pi}}{2} \\qquad x \\in \\mathbb{R}
\\]

### 3. Diğer gösterimler

Karekök: \\(\\sqrt[3]{x}\\), Mutlak değer: \\(|x|\\), Vektör: \\(\\vec{v}\\), Matris: \\(\\begin{pmatrix} 1 & 2 \\\\ 3 & 4 \\end{pmatrix}\\)

### 4. Mantıksal ve küme simgeleri

\\[
\\forall \\epsilon > 0, \\exists \\delta > 0 : |x - x_{0}| < \\delta \\Rightarrow |f(x) - f(x_{0})| < \\epsilon
\\]

\\[
\\mathbb{R}, \\mathbb{Z}, \\mathbb{N}, \\mathbb{Q}, \\mathbb{C}, \\emptyset, \\varnothing, \\subseteq, \\supseteq, \\in, \\notin, \\cap, \\cup, \\times, \\bigcirc
\\]

### 5. Ok ve benzeri semboller

\\(\\dots\\), \\(\\cdots\\), \\(\\leftarrow,\\ \\Rightarrow\\), \\(\\leftrightarrow\\), \\(\\mapsto\\), \\(\\uparrow\\), \\(\\downarrow\\)
''';

      final spans = await parseFull(tester, sample);
      // 6 display blocks (sections 1, 2 and 4) + 11 inline spans (3 and 5).
      final math = collectMath(spans);
      expect(math, hasLength(17));
      expect(math.where((m) => m.display), hasLength(6));
      expect(math.where((m) => !m.display), hasLength(11));
      expect(find.byType(SafeMathTex), findsNWidgets(17));
      final text = collectText(spans);
      // Headings and prose survive as text…
      expect(text, contains('1. Temel Yunan harfleri'));
      expect(text, contains('5. Ok ve benzeri semboller'));
      expect(text, contains('Karekök'));
      // …and no raw LaTeX source leaks into the text spans.
      expect(text, isNot(contains('\\alpha')));
      expect(text, isNot(contains('\\frac{')));
      expect(text, isNot(contains('\\begin{pmatrix}')));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a still-open \\[ block: literal when finished, provisional math while streaming',
        (tester) async {
      const partial = 'Yaklaşık:\n\\[\n\\frac{n(n+';
      // Finalized rules (message complete): an unclosed \[ stays literal.
      final done = await parseFull(tester, partial, isFinished: true);
      expect(collectMath(done), isEmpty);
      expect(collectText(done), contains('\\frac{n(n+'));
      expect(tester.takeException(), isNull);

      // Streaming: the closer is synthesized at the frontier, so the partial
      // equation renders as display math right away. The incomplete LaTeX
      // degrades to the literal source INSIDE SafeMathTex — never a crash,
      // and never raw \[ / \] delimiters in the bubble.
      final live = await parseFull(tester, partial, isFinished: false);
      final math = collectMath(live);
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, '\\frac{n(n+');
      expect(tester.takeException(), isNull);

      // …and it snaps to the identical finalized result once the real
      // closer arrives — the provisional layer hands off seamlessly.
      final complete = '${partial}1)(2n+1)}{6}\n\\]';
      final closed = collectMath(await parseFull(tester, complete));
      expect(closed, hasLength(1));
      expect(closed.first.display, isTrue);
      expect(closed.first.latex, '\\frac{n(n+1)(2n+1)}{6}');
    });

    testWidgets(
        'a still-open \\( span: literal when finished, provisional math while streaming',
        (tester) async {
      const partial = r'Partial: \(x + \frac{1}{2}';
      final done = await parseFull(tester, partial, isFinished: true);
      expect(collectMath(done), isEmpty);
      expect(collectText(done), contains(r'\frac{1}{2}'));

      final live = await parseFull(tester, partial, isFinished: false);
      final math = collectMath(live);
      expect(math, hasLength(1));
      expect(math.first.latex, r'x + \frac{1}{2}');
      expect(tester.takeException(), isNull);

      // The real closer hands off to the finalized parser seamlessly.
      final closed = collectMath(await parseFull(tester, '$partial\\)'));
      expect(closed, hasLength(1));
      expect(closed.first.latex, r'x + \frac{1}{2}');
    });

    testWidgets('fenced code blocks keep the delimiters literal',
        (tester) async {
      const text = '''
LaTeX source:

```latex
\\[
E = mc^2
\\]
ve \\(x\\)
```
''';
      await parseFull(tester, text);
      expect(find.byType(CodeBlockWidget), findsOneWidget);
      expect(find.byType(SafeMathTex), findsNothing);
      // 'latex' is not a language the highlighter package knows, so the
      // block schedules a background auto-detect pass (Future(() {...})).
      // Advance the clock so that timer fires inside the test instead of
      // leaking out and tripping the binding's "timers pending" invariant.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('inline code spans keep \\(...\\) literal', (tester) async {
      final spans =
          await parseFull(tester, r'Run `\(\sqrt{2}\)` literally.');
      expect(collectMath(spans), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('markdown markup inside \\[...\\] stays inert', (tester) async {
      final math =
          collectMath(await parseFull(tester, '\\[\n- x + y = 0\n\\]'));
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, '- x + y = 0');
    });

    testWidgets('mid-line \\[ \\] stays plain text, \\( \\) still renders',
        (tester) async {
      final spans =
          await parseFull(tester, 'note \\[a\\] and \\(b\\) inline');
      final math = collectMath(spans);
      expect(math, hasLength(1));
      expect(math.first.latex, 'b');
      expect(collectText(spans), contains('\\[a\\]'));
    });

    testWidgets('display math with trailing text stays literal', (tester) async {
      final spans = await parseFull(tester, r'\[x\] trailing text');
      expect(collectMath(spans), isEmpty);
      expect(collectText(spans), contains(r'\[x\]'));
    });

    testWidgets('mixed Markdown and math renders both', (tester) async {
      const text = '''
**Kuadratik formula**

\\[
x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a}
\\]

When \\(b^2 - 4ac \\geq 0\\), real roots exist.
''';
      final spans = await parseFull(tester, text);
      final math = collectMath(spans);
      expect(math, hasLength(2));
      expect(math.first.display, isTrue);
      expect(math.last.display, isFalse);
      final rendered = collectText(spans);
      expect(rendered, contains('Kuadratik formula'));
      expect(rendered, contains('real roots exist.'));
    });

    testWidgets(r'$$ and \[ \] styles coexist in one message', (tester) async {
      const text = r'''Old style: $$a^2$$

New style:
\[
b^2
\]''';
      final math = collectMath(await parseFull(tester, text));
      expect(math, hasLength(2));
      expect(math.first.display, isTrue); // legacy $$
      expect(math.last.display, isTrue); // TeX \[ \]
    });
  });

  _registerMathWidgets();

  _registerStreaming();

}
