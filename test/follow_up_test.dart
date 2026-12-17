import 'package:flutter_test/flutter_test.dart';
import 'package:cortex/chat/services/follow_up.dart';
import 'package:cortex/chat/services/extensions.dart';

void main() {
  test(
    'Same answer reflects recent topic and tone without copying private text',
    () {
      const answer = 'Bu konuda bir sonraki aşamaya geçebiliriz.';
      expect(
        followUp(
          answer,
          'tr',
          history: ['kanka sınavım var', 'kanka önce tekrar'],
        ),
        'kanka hadi beni bi test et',
      );
      expect(
        followUp(answer, 'tr', history: ['Sınava hazırlayabilir misiniz?']),
        contains('sorar mısınız?'),
      );
      expect(
        followUp(answer, 'tr', history: ['gruba mesaj yaz', 'özel bilgi']),
        'daha doğal bir dille yazar mısın',
      );
      expect(
        followUp(answer, 'tr', history: ['bu soruyu çöz'], photo: true),
        contains('diğer soruyu'),
      );
    },
  );
  test('Offers a contextual follow-up only for relevant replies', () {
    expect(followUp('Merhaba', 'tr'), isNull);
    expect(followUp('Çözüm şu şekilde', 'tr'), contains('Adım'));
    expect(followUp('1. A 2. B', 'tr'), contains('Hangisi'));
    expect(followUp('Result', 'en', photo: true), contains('image'));
    expect(followUp('a' * 500, 'tr'), contains('özet'));
  });
  test('Switching tools preserves the draft and replaces the prompt', () {
    for (final tool in DraftExtension.values) {
      final first = tool.apply('ödev', true);
      expect(tool.apply(first, true), first);
      expect(
        DraftExtension.plan.apply(first, false),
        DraftExtension.plan.apply('ödev', false),
      );
    }
  });
}
