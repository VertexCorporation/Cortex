part of '../latex_rendering_test.dart';

void _registerMathWidgets() {
  group('SafeMathTex widget', () {
    testWidgets('renders valid LaTeX through flutter_math_fork',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SafeMathTex(latex: 'x^2', textStyle: TextStyle()),
        ),
      ));

      expect(find.byType(Math), findsOneWidget);
    });

    testWidgets('falls back to the literal source text on malformed LaTeX',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SafeMathTex(latex: r'\frac{', textStyle: TextStyle()),
        ),
      ));

      // flutter_math_fork always constructs the Math widget; a parse error
      // makes its build render the onErrorFallback subtree instead. The
      // literal source must therefore appear as plain text.
      expect(find.byType(Math), findsOneWidget);
      expect(
        find.text(r'\frac{'),
        findsOneWidget,
        reason: 'onErrorFallback must render the literal source text',
      );
    });

    testWidgets('display mode scrolls horizontally behind fog edges',
        (tester) async {
      const wideLatex =
          r'\frac{a+b+c+d}{e+f+g+h}+\frac{a+b+c+d}{e+f+g+h}+\frac{a+b+c+d}{e+f+g+h}';
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: SafeMathTex(
              latex: wideLatex,
              textStyle: TextStyle(),
              display: true,
            ),
          ),
        ),
      ));
      await tester.pump();

      // Wide equations get the code-block treatment: horizontal scroll
      // wrapped in the shared fog-edge widget (lib/fog.dart).
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byType(ScrollFogHorizontal), findsOneWidget);
      expect(find.byType(Math), findsOneWidget);
    });

    testWidgets('display math lays out inside a real RichText paragraph',
        (tester) async {
      // Regression guard: the display span must not crash under the
      // constraints a WidgetSpan gets inside RichText.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: Builder(
              builder: (context) {
                final spans = processInlineElements(
                    context, r'Before $$x^2$$ after', RegexPatterns.inlinePatterns, 16);
                return RichText(text: TextSpan(children: spans));
              },
            ),
          ),
        ),
      ));
      await tester.pump();

      expect(find.byType(SafeMathTex), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders every construct of the Greek-letter sample',
        (tester) async {
      // Every LaTeX command used by the five-section sample must parse in
      // flutter_math_fork — i.e. no onErrorFallback to the literal source.
      const constructs = [
        r'\alpha, \beta, \gamma, \delta, \epsilon, \varepsilon, \zeta, \eta',
        r'\theta, \iota, \kappa, \lambda, \mu, \nu, \xi, \omicron, \pi',
        r'\rho, \sigma, \tau, \upsilon, \phi, \varphi, \chi, \psi, \omega',
        r'\Gamma, \Delta, \Theta, \Lambda, \Xi, \Pi, \Sigma, \Upsilon, \Phi, \Psi, \Omega',
        r'\sum_{i=1}^{n} i^{2} = \frac{n(n+1)(2n+1)}{6}',
        r'\prod_{i=1}^{n} i = n!',
        r'\int_{0}^{\infty} e^{-x^{2}}\,dx = \frac{\sqrt{\pi}}{2}',
        r'\oint_C F \cdot dr',
        r'\sqrt[3]{x}',
        r'|x|',
        r'\vec{v}',
        r'\begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix}',
        r'\forall \epsilon > 0, \exists \delta > 0',
        r'\mathbb{R}, \mathbb{Z}, \mathbb{N}, \mathbb{Q}, \mathbb{C}',
        r'\emptyset, \varnothing, \subseteq, \supseteq, \in, \notin',
        r'\cap, \cup, \times, \bigcirc',
        r'\dots, \cdots, \leftarrow, \rightarrow, \leftrightarrow',
        r'\mapsto, \uparrow, \downarrow, \Rightarrow',
        r'a \qquad b \quad c \, d \: e \; f',
      ];
      for (final latex in constructs) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SafeMathTex(latex: latex, textStyle: TextStyle()),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'crashed on: $latex');
        expect(
          find.text(latex),
          findsNothing,
          reason: 'unsupported by flutter_math_fork, fell back: $latex',
        );
      }
    });
  });

  group('LaTeX multline environments', () {
    test('normalizes a complete multline to aligned, keeping every row', () {
      const latex =
          '\\begin{multline}\nS_n = 1 \\\\\n\\quad + 2 \\\\\n\\dots\n\\end{multline}';
      expect(normalizeMultiline(latex),
          '\\begin{aligned}\nS_n = 1 \\\\\n\\quad + 2 \\\\\n\\dots\n\\end{aligned}');
    });

    test('handles the starred form and drops a trailing row break', () {
      expect(normalizeMultiline(r'\begin{multline*}a \\ b \\\end{multline*}'),
          r'\begin{aligned}a \\ b\end{aligned}');
    });

    test('auto-closes a still-streaming multline so partial rows render', () {
      expect(normalizeMultiline(r'\begin{multline}' '\n' r'S_n = 1 \\'),
          r'\begin{aligned}' '\n' r'S_n = 1' r'\end{aligned}');
    });

    test('leaves every other environment untouched (same instance)', () {
      const aligned = r'\begin{aligned}x &= 1 \\ y &= 2\end{aligned}';
      expect(normalizeMultiline(aligned), same(aligned));
      const cases = r'\begin{cases}a & b\end{cases}';
      expect(normalizeMultiline(cases), same(cases));
      const matrix = r'\begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix}';
      expect(normalizeMultiline(matrix), same(matrix));
      expect(normalizeMultiline('x^2'), 'x^2');
    });

    testWidgets('renders the canonical \$\$-wrapped multline from LLM output',
        (tester) async {
      const text =
          '\$\$\n\\begin{multline}\nS_n = \\sum_{k=1}^{n} k \\\\\n     = \\frac{n(n+1)}{2}\n\\end{multline}\n\$\$';
      final math =
          collectMath(await parseFull(tester, text, isFinished: true));
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      // The span carries the model's source verbatim…
      expect(math.first.latex,
          '\n\\begin{multline}\nS_n = \\sum_{k=1}^{n} k \\\\\n     = \\frac{n(n+1)}{2}\n\\end{multline}\n');
      // …and the normalization maps it to aligned for flutter_math_fork:
      expect(
          normalizeMultiline(math.first.latex),
          '\n\\begin{aligned}\nS_n = \\sum_{k=1}^{n} k \\\\\n'
          '     = \\frac{n(n+1)}{2}\n\\end{aligned}\n');
      // The normalized body actually parses in flutter_math_fork — a parse
      // failure would fall back to a Text with this exact literal source.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SafeMathTex(latex: math.first.latex, textStyle: TextStyle()),
        ),
      ));
      await tester.pump();
      expect(find.byType(Math), findsOneWidget);
      expect(find.text(math.first.latex), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('multline works inside the \\[...\\] display pipeline too',
        (tester) async {
      const text = '\\[\n\\begin{multline}\nA \\\\\nB\n\\end{multline}\n\\]';
      final math =
          collectMath(await parseFull(tester, text, isFinished: true));
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      // The block handler trims the captured body:
      expect(math.first.latex, '\\begin{multline}\nA \\\\\nB\n\\end{multline}');
      expect(normalizeMultiline(math.first.latex),
          '\\begin{aligned}\nA \\\\\nB\n\\end{aligned}');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SafeMathTex(latex: math.first.latex, textStyle: TextStyle()),
        ),
      ));
      await tester.pump();
      expect(find.byType(Math), findsOneWidget);
      expect(find.text(math.first.latex), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
