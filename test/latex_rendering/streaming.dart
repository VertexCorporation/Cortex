part of '../latex_rendering_test.dart';

void _registerStreaming() {
  group('Provisional streaming rendering (parseText layer)', () {
    bool hasBoldStyle(List<InlineSpan> spans) => spans.any((span) {
          if (span is TextSpan) {
            if (span.style?.fontWeight == FontWeight.bold) return true;
            if (span.children != null) return hasBoldStyle(span.children!);
          }
          return false;
        });

    testWidgets('dangling ** renders bold while streaming, literal once finished',
        (tester) async {
      const text = 'The answer is **42 and counting';
      final live = await parseFull(tester, text, isFinished: false);
      expect(collectText(live), isNot(contains('**')));
      expect(collectText(live), contains('42 and counting'));
      expect(hasBoldStyle(live), isTrue);

      final done = await parseFull(tester, text, isFinished: true);
      expect(collectText(done), contains('**42'));
      expect(hasBoldStyle(done), isFalse);
    });

    testWidgets('dangling \\[ stops at the blank line: later prose survives',
        (tester) async {
      const text = 'Intro:\n\\[\nx = y\n\nUnrelated prose follows.';
      final live = await parseFull(tester, text, isFinished: false);
      final math = collectMath(live);
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, 'x = y');
      expect(collectText(live), contains('Unrelated prose follows.'));
      expect(tester.takeException(), isNull);

      final done = await parseFull(tester, text, isFinished: true);
      expect(collectMath(done), isEmpty);
      expect(collectText(done), contains('Unrelated prose follows.'));
    });

    testWidgets('dangling \$\$ renders display math while streaming',
        (tester) async {
      const text = 'Eqs:\n\$\$x + y';
      final live = await parseFull(tester, text, isFinished: false);
      final math = collectMath(live);
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, 'x + y');

      final done = await parseFull(tester, text, isFinished: true);
      expect(collectMath(done), isEmpty);
    });

    testWidgets('a streaming multline renders as soon as \\[ opens',
        (tester) async {
      const partial = 'Derivation:\n\\[\n\\begin{multline}\nS_n = 1 \\\\\n';
      final live = await parseFull(tester, partial, isFinished: false);
      final math = collectMath(live);
      expect(math, hasLength(1));
      expect(math.first.display, isTrue);
      expect(math.first.latex, '\\begin{multline}\nS_n = 1 \\\\');
      // The normalized partial body actually renders (auto-closed to
      // aligned) — the multline arrives line by line as math, not as raw
      // source, and a literal fallback would show this exact string.
      expect(find.byType(Math), findsOneWidget);
      expect(find.text(math.first.latex), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an open code fence renders CodeBlockWidget immediately',
        (tester) async {
      const text = 'Example:\n```dart\nprint(1);';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(CodeBlockWidget), findsOneWidget);

      final done = await parseFull(tester, text, isFinished: true);
      expect(find.byType(CodeBlockWidget), findsNothing);
      expect(collectText(done), contains('print(1);'));
    });

    testWidgets('currency prose never becomes math, even mid-stream',
        (tester) async {
      const text = 'It costs \$5 or \$10 today.';
      final live = await parseFull(tester, text, isFinished: false);
      expect(collectMath(live), isEmpty);
      expect(collectText(live), contains('\$5'));
    });

    testWidgets('a dangling code span beats a dangling \\( on the same line',
        (tester) async {
      const text = 'Run `\\(x + now';
      final live = await parseFull(tester, text, isFinished: false);
      expect(collectMath(live), isEmpty);
      // The synthesized code chip holds the partial math source literally.
      expect(find.text('\\(x + now'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('incomplete LaTeX in a synthesized span never crashes',
        (tester) async {
      const text = 'Broken:\n\\[\n\\frac{n(n+ \\begin{multline} ^^{';
      final live = await parseFull(tester, text, isFinished: false);
      expect(collectMath(live), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a closed message renders identically streaming or finished',
        (tester) async {
      const text = '**Bold**, \\(\\alpha\\), `code`, ~~gone~~ and \\(\\beta\\).';
      final live =
          collectText(await parseFull(tester, text, isFinished: false));
      final done =
          collectText(await parseFull(tester, text, isFinished: true));
      expect(live, done);
      expect(live, isNot(contains('**')));
      expect(live, isNot(contains('\\(')));
    });
    testWidgets('a forming table renders as a real Table while streaming',
        (tester) async {
      const text = '| Model | Context | Price';
      final live = await parseFull(tester, text, isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('Model', findRichText: true), findsOneWidget);
      expect(find.text('Context', findRichText: true), findsOneWidget);
      expect(find.text('Price', findRichText: true), findsOneWidget);
      expect(collectText(live), isNot(contains('| Model')));
      expect(tester.takeException(), isNull);

      final done = await parseFull(tester, text, isFinished: true);
      expect(find.byType(Table), findsNothing);
      expect(collectText(done), contains('| Model | Context | Price'));
    });

    testWidgets('the provisional table grows as cells stream in',
        (tester) async {
      await parseFull(tester, '| A | B', isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(
          tester
              .widget<Table>(find.byType(Table))
              .children
              .first
              .children
              .length,
          2);

      await parseFull(tester, '| A | B | C', isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(
          tester
              .widget<Table>(find.byType(Table))
              .children
              .first
              .children
              .length,
          3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a real separator hands off seamlessly to the finalized parser',
        (tester) async {
      const text = '| A | B |\n|---|---|\n| 1 | 2 |';
      for (final finished in [false, true]) {
        await parseFull(tester, text, isFinished: finished);
        expect(find.byType(Table), findsOneWidget);
        // The separator row is consumed by the grammar — header + one data
        // row renders two TableRows, identically in both modes.
        expect(tester.widget<Table>(find.byType(Table)).children.length, 2);
        expect(find.text('A', findRichText: true), findsOneWidget);
        expect(find.text('1', findRichText: true), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a live table absorbs the row still being typed',
        (tester) async {
      const text = '| A | B |\n|---|\n| 1';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(tester.widget<Table>(find.byType(Table)).children.length, 2);
      expect(find.text('1', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('multiple streamed rows render before any separator',
        (tester) async {
      const text = '| A | B |\n| 1 | 2 |\n| 3';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(tester.widget<Table>(find.byType(Table)).children.length, 3);
      expect(find.text('3', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('escaped pipes stay content in a streamed table',
        (tester) async {
      const text = r'| A \| B | C';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('C', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('inline closers land inside the forming cells', (tester) async {
      const text = '| A | **B';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('B', findRichText: true), findsOneWidget);
      expect(find.textContaining('**', findRichText: true), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('prose pipes never stream into a table', (tester) async {
      await parseFull(tester, 'Pick a | b or c', isFinished: false);
      expect(find.byType(Table), findsNothing);
      final mathProse = await parseFull(
          tester, '|x| is the absolute value of x.', isFinished: false);
      expect(find.byType(Table), findsNothing);
      expect(collectText(mathProse), contains('|x|'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('an open fence shields pipe syntax from table detection',
        (tester) async {
      const text = '```sql\nSELECT a | b FROM t';
      await parseFull(tester, text, isFinished: false);
      expect(find.byType(CodeBlockWidget), findsOneWidget);
      expect(find.byType(Table), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('incomplete row shapes never crash while streaming',
        (tester) async {
      for (final t in ['|', '| Foo |']) {
        await parseFull(tester, t, isFinished: false);
        expect(tester.takeException(), isNull);
        expect(find.byType(Table), findsNothing);
      }
      await parseFull(tester, '| Foo | Bar', isFinished: false);
      expect(tester.takeException(), isNull);
      expect(find.byType(Table), findsOneWidget);
    });

  });
}
