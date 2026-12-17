/// Draft-only extensions. Media operations keep their own capability and credit checks.
enum DraftExtension {
  summary(
    'Özetle',
    'Summarize',
    'Ana fikirleri kısa maddeler halinde özetle.',
    'Summarize the key ideas in short bullets.',
  ),
  explain(
    'Sadeleştir',
    'Simplify',
    'Basit bir örnekle adım adım açıkla.',
    'Explain step by step with a simple example.',
  ),
  plan(
    'Plan çıkar',
    'Make a plan',
    'Uygulanabilir bir görev listesi hazırla ve önceliklendir.',
    'Make a prioritized checklist with actionable steps.',
  ),
  compare(
    'Karşılaştır',
    'Compare',
    'Seçenekleri artıları ve eksileriyle bir tabloda karşılaştır.',
    'Compare the options in a table of pros and cons.',
  ),
  translate(
    'Türkçeye çevir',
    'Translate to English',
    'Anlamı koruyarak Türkçeye çevir.',
    'Translate into English while preserving the meaning.',
  );

  const DraftExtension(
    this.trTitle,
    this.enTitle,
    this.trPrompt,
    this.enPrompt,
  );
  final String trTitle, enTitle, trPrompt, enPrompt;

  String apply(String draft, bool tr) {
    for (final tool in values) {
      for (final instruction in [tool.trPrompt, tool.enPrompt]) {
        final prefix = '$instruction\n\n';
        if (draft.startsWith(prefix)) {
          draft = draft.substring(prefix.length);
        }
      }
    }
    return '${tr ? trPrompt : enPrompt}\n\n$draft';
  }
}
