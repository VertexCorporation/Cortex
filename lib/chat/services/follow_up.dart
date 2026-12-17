/// On-device suggestion. History is newest first and is never persisted here.
String? followUp(
  String reply,
  String language, {
  bool photo = false,
  Iterable<String> history = const [],
}) {
  final text = reply.trim().toLowerCase();
  if (text.isEmpty || !['tr', 'en'].contains(language)) return null;
  final turns = history
      .take(5)
      .map((s) => s.trim())
      .where(
        (s) =>
            s.isNotEmpty &&
            s.length <= 500 &&
            !s.contains('://') &&
            !s.contains(String.fromCharCode(96)),
      )
      .toList();
  final recent = turns.take(2).join(' ').toLowerCase();
  final tr = language == 'tr' || RegExp('[çğıöşü]').hasMatch(recent);
  final casual = RegExp(
    r'^(kanka|dostum|bro|aga|dude|hey)(?:[ ,!]|$)',
    caseSensitive: false,
  );
  final counts = <String, int>{};
  for (final turn in turns) {
    final word = casual.firstMatch(turn)?.group(1)?.toLowerCase();
    if (word != null) counts[word] = (counts[word] ?? 0) + 1;
  }
  final formal = RegExp('misiniz|mısınız|musunuz|müsünüz|could you please')
      .hasMatch(recent);
  final nickname = counts.keys.where((k) => counts[k]! >= 2).firstOrNull;
  final brief = RegExp('kısa|özet|hızlı|uzatma|brief|quick').hasMatch(recent);
  final informal =
      !formal &&
      (nickname != null ||
          casual.hasMatch(recent) ||
          RegExp('bi |şuna|hadi|pls').hasMatch(recent));
  final lower =
      turns.isNotEmpty && turns.first[0] != turns.first[0].toUpperCase();
  final question = turns.isEmpty || turns.any((t) => t.endsWith('?')) || formal;
  String style(String phrase) {
    if (turns.isEmpty) return phrase;
    if (formal) {
      phrase = phrase
          .replaceAll('mısın?', 'mısınız?')
          .replaceAll('misin?', 'misiniz?');
      if (!tr) {
        phrase =
            'Could you please ' +
            phrase[0].toLowerCase() +
            phrase.substring(1).replaceFirst(RegExp(r'[.?]$'), '') +
            '?';
      }
    }
    if (nickname != null && !formal) {
      phrase = nickname + ' ' + phrase[0].toLowerCase() + phrase.substring(1);
    }
    if (!question && phrase.endsWith('?')) {
      phrase = phrase.substring(0, phrase.length - 1);
    }
    if (lower) return phrase[0].toLowerCase() + phrase.substring(1);
    return phrase[0].toUpperCase() + phrase.substring(1);
  }

  String ask(String normal, String short, String english) =>
      style(tr ? (informal ? short : normal) : english);
  final combined = (turns.firstOrNull ?? '').toLowerCase() + ' ' + text;
  bool has(String pattern) => RegExp(pattern).hasMatch(combined);
  if (photo && RegExp('sayfa|ödev|soru|çöz|page|exercise').hasMatch(recent)) {
    return ask(
      'Diğer soruyu da çözer misin?',
      'diğerini de böyle çöz',
      'Solve the next one the same way',
    );
  }
  if (photo) {
    return ask(
      'Görseli biraz daha açıklar mısın?',
      'görseli bi açar mısın?',
      'Explain the image in more detail',
    );
  }
  if (has('hata|çök|crash|exception|error|bugfix')) {
    return ask(
      'Düzeltmeyi nasıl doğrularım?',
      'bunu nasıl test edelim?',
      'Show me how to verify the fix',
    );
  }
  if (text.contains(String.fromCharCode(96) * 3) ||
      has('flutter|python|javascript|kod yaz')) {
    return ask(
      'Kodu nasıl test edebilirim?',
      'bi de testini yaz',
      'Show me how to test the code',
    );
  }
  if (has('denklem|equation|matematik|hesapla|integral|çözüm|solution')) {
    if (recent.contains('adım adım')) {
      return ask(
        'Benzer bir soru hazırlar mısın?',
        'benzer bi soru daha sor',
        'Give me a similar exercise',
      );
    }
    return ask(
      'Adım adım anlatır mısın?',
      'adım adım anlatsana',
      'Walk me through the steps',
    );
  }
  if (has('sınav|konu tekrarı|quiz|exam|ders çalış')) {
    return ask(
      'Bu konudan beş soru sorar mısın?',
      'hadi beni bi test et',
      'Quiz me on this topic',
    );
  }
  if (has('mesaj|gruba|mail |e-posta|email|draft')) {
    return ask(
      'Daha doğal bir dille yazar mısın?',
      'bunu benim ağzımdan yaz',
      'Rewrite this in my voice',
    );
  }
  if (has('karşılaştır|hangisi|farkı|compare|versus')) {
    return ask(
      'Artılarını ve eksilerini sıralar mısın?',
      'sence hangisini seçeyim?',
      'Compare the pros and cons',
    );
  }
  if (text.contains('1. ') && text.contains('2. ')) {
    return ask(
      'Hangisiyle başlayayım?',
      'ilk hangisini yapalım?',
      'Suggest where to start',
    );
  }
  if (text.length > 450 || (brief && text.length > 150)) {
    return ask(
      'Kısaca özetler misin?',
      'kısaca özetle',
      'Summarize the key points',
    );
  }
  if (text.length < 65 || text.endsWith('?')) return null;
  return ask(
    'Bir örnek verir misin?',
    'bi örnek versene',
    'Give me an example',
  );
}
