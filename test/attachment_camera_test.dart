import 'dart:async';

import 'package:camera/camera.dart';
import 'package:cortex/chat/screen/widgets/bottom/panels/attachments/sheet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(
  Future<List<CameraDescription>> Function() discover,
  VoidCallback back,
) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(
    body: AttachmentCamera(
      images: true,
      video: true,
      discover: discover,
      back: back,
      accept: (_) async => fail('No capture expected'),
      acceptVideo: (_) async => fail('No recording expected'),
    ),
  ),
);

void main() {
  testWidgets('a stale discovery cannot replace the resumed camera state', (
    tester,
  ) async {
    final first = Completer<List<CameraDescription>>();
    var calls = 0;
    var backs = 0;
    await tester.pumpWidget(
      host(() async {
        if (++calls == 1) return first.future;
        return [];
      }, () => backs++),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    first.completeError(CameraException('CameraAccessDenied', null));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('No camera found.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    expect(backs, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'denied permission offers settings and ignores late results after close',
    (tester) async {
      final next = Completer<List<CameraDescription>>();
      var calls = 0;
      await tester.pumpWidget(
        host(() async {
          if (++calls == 1) {
            throw CameraException('CameraAccessDeniedWithoutPrompt', null);
          }
          return next.future;
        }, () {}),
      );
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(AttachmentCamera)),
      )!;
      expect(find.text(l.cameraAccessNeeded), findsOneWidget);
      expect(find.text(l.settings), findsOneWidget);
      await tester.tap(find.text(l.retry));
      await tester.pump();
      expect(calls, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      next.complete([]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
