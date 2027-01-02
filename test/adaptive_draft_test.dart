import 'package:cortex/chat/screen/widgets/bottom/input/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the dock follows the focused width on typing and deletion',
      (tester) async {
    for (final width in [320.0, 390.0, 430.0, 800.0]) {
      for (final direction in TextDirection.values) {
        bool dock(String text) => composerNeedsToolbar(
              text, width, const TextStyle(fontSize: 16), direction,
              TextScaler.noScaling, const Locale('tr'),
            );
        expect(dock(''), isFalse);
        expect(dock('a\nb'), isFalse);
        expect(dock('a\nb\nc'), isTrue);
        expect(dock(List.filled(80, 'merhaba').join(' ')), isTrue);
        expect(dock('a\nb'), isFalse);
      }
    }
  });
}
