import 'package:cortex/chat/messages/activity.dart';
import 'package:cortex/chat/screen/widgets/thinking.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  Widget view(ActivityState state, {bool reduced = false}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Column(
          children: [
            ToolActivityWidget(
              activity: ChatActivity('read_document', state, id: 'a'),
            ),
            WebActivityWidget(
              active: state == ActivityState.running,
              sources: const ['https://example.com'],
              scale: 1,
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets('search and tool highlights crossfade out on completion', (tester) async {
    await tester.pumpWidget(view(ActivityState.running));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsNWidgets(2));
    await tester.pumpWidget(view(ActivityState.done));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(Shimmer), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(Shimmer), findsNothing);
  });

  testWidgets('requesting user approval ends the running effect', (tester) async {
    await tester.pumpWidget(view(ActivityState.running));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(view(ActivityState.approval));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Shimmer), findsNothing);
    expect(find.text('Awaiting approval'), findsOneWidget);
  });

  testWidgets('a wrapping status does not shift the outgoing line', (tester) async {
    Widget row(String name, ActivityState state) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 240,
          child: ToolActivityWidget(
            activity: ChatActivity(name, state, id: 'step'),
          ),
        ),
      ),
    );

    await tester.pumpWidget(row('calculate', ActivityState.running));
    await tester.pump(const Duration(milliseconds: 300));
    final origin = tester.getTopLeft(find.byType(Shimmer));
    await tester.pumpWidget(
      row('plugin:Gmail | Retrieve the latest messages', ActivityState.failed),
    );
    expect(tester.getTopLeft(find.byType(Shimmer)), origin);
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.byType(Shimmer), findsNothing);
  });

  testWidgets('reduced motion uses static labels', (tester) async {
    await tester.pumpWidget(view(ActivityState.running, reduced: true));
    expect(find.byType(Shimmer), findsNothing);
  });
}
