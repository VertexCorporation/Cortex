import 'package:cortex/chat/services/title.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty and attachment-only titles use the folder fallback', () {
    expect(initialChatTitle('   '), '📁');
    expect(initialChatTitle(''), '📁');
  });

  test('a truncated title matches the value saved by storage', () {
    const prefix = '1234567890123456789012345678901';
    expect(initialChatTitle('  $prefix next word'), prefix);
    expect(initialChatTitle('${prefix}89'), '${prefix}8');
    expect(initialChatTitle('${prefix}👩‍💻!'), '${prefix}👩‍💻');
  });

  test('generated titles keep language, punctuation and complete characters', () {
    expect(generatedChatTitle("  Türkiye'nin\n  yapay zekâsı "), "Türkiye'nin yapay zekâsı");
    final full = List.filled(40, '👩‍💻').join();
    expect(generatedChatTitle('$full!'), full);
    expect(generatedChatTitle('  '), isEmpty);
  });
}
