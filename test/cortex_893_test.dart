import 'dart:convert';
import 'dart:io';

import 'package:cortex/brand/icon.dart';
import 'package:cortex/chat/messages/tiles/ai/reveal_timeline.dart';
import 'package:cortex/login/backend.dart';
import 'package:cortex/settings/widgets/panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('account absence excludes cancellation, invalid credentials and network errors', () {
    expect(
      isMissingSocialAccount(PlatformException(code: 'auth/user-not-found')),
      isTrue,
    );
    for (final code in [
      'network-request-failed',
      'canceled',
      'invalid-credential',
      'wrong-password',
    ]) {
      expect(isMissingSocialAccount(PlatformException(code: code)), isFalse);
    }
  });
  test('Vertex assets resolve to single lowercase filenames', () {
    for (final path in VertexIcon.assets.values) {
      expect(File(path).existsSync(), isTrue, reason: path);
      expect(path.split('/').last, matches(r'^[a-z]+\.svg$'));
    }
  });
  test(
    'all language files cover the source keys and interpolation parameters',
    () {
      Map<String, dynamic> read(File f) =>
          jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final en = read(File('lib/l10n/app_en.arb'));
      Set<String> args(String s) =>
          RegExp(r'\{[A-Za-z_]\w*\}').allMatches(s).map((m) => m[0]!).toSet();
      for (final file in Directory(
        'lib/l10n',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.arb'))) {
        final d = read(file);
        for (final k in en.keys.where((k) => !k.startsWith('@'))) {
          expect(d[k], isA<String>(), reason: '${file.path} $k');
          expect(args(d[k]), args(en[k]), reason: '${file.path} $k');
        }
      }
    },
  );
  test('wrap prediction never mutates streamed graphemes or TeX', () {
    final timeline = RevealTimeline()..reset('', complete: false);
    addTearDown(timeline.dispose);
    var text = '';
    for (final part in [
      'Merhaba ',
      r'\frac',
      '{a}',
      r'{b}',
      '\n',
      '🌍',
      ' e\u0301',
    ]) {
      text += part;
      timeline.accept(text, complete: false);
      final before = timeline.visibleText;
      expect(timeline.layoutHint.length, lessThanOrEqualTo(48));
      expect(timeline.visibleText, before);
      timeline.advance(const Duration(milliseconds: 16));
      expect(text.startsWith(timeline.visibleText), isTrue);
    }
    timeline.accept(text, complete: true);
    for (var i = 0; i < 100 && !timeline.visualComplete; i++) {
      timeline.advance(const Duration(milliseconds: 16));
      expect(text.startsWith(timeline.visibleText), isTrue);
    }
    expect(timeline.visibleText, text);
    expect(timeline.visualComplete, isTrue);
  });
  testWidgets(
    'settings value and disclosure are flush with the trailing gutter',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 340,
              child: SettingRow('Theme', () {}, value: 'Dark'),
            ),
          ),
        ),
      );
      final arrow = tester.getRect(find.byType(VertexIcon));
      expect(340 - arrow.right, 16);
      final value = tester.widget<Text>(find.text('Dark'));
      expect(value.textAlign, TextAlign.end);
      expect(tester.takeException(), isNull);
    },
  );
}
