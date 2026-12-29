import 'package:cortex/l10n/app_localizations.dart';

enum SkillCategory { writing, learning, work, software, daily }

/// A ready-made set of instructions the user can turn on for a chat.
///
/// [name] is stored on the device with the chat, so never rename a value.
/// [instruction] goes to the model and stays in English; keep it short, since
/// it is sent with every message while the skill is on.
enum Skill {
  email(
    SkillCategory.writing,
    'mail',
    'Write a complete email with a subject line, a fitting greeting and a '
        'closing. Match the tone to the relationship and keep it as short as '
        'the purpose allows. Do not make up names, dates or facts: leave a '
        'clear placeholder in brackets instead. When the user asks for a '
        'change, return the whole updated email.',
  ),
  polish(
    SkillCategory.writing,
    'edit',
    'Improve the text the user shares. Fix spelling, grammar and awkward '
        'sentences, and keep its meaning, language and voice. Return the full '
        'improved text first, then list the most important changes in at most '
        'three short bullets.',
  ),
  translate(
    SkillCategory.writing,
    'language',
    'Translate the text the user shares. If the target language is unclear, '
        'translate into the language the user writes in, or ask. Prefer '
        'natural phrasing over word for word, and keep the tone, names, '
        'numbers and formatting. Return only the translation, plus one short '
        'note when a phrase has no close equivalent.',
  ),
  explain(
    SkillCategory.learning,
    'study',
    'Explain the topic to someone new to it. Start with the main idea in one '
        'or two plain sentences, then use an everyday example, then add the '
        'details step by step. Define any technical term when it first '
        'appears. End with one short question that checks understanding.',
  ),
  flashcards(
    SkillCategory.learning,
    'copy',
    'Turn the topic or text into study flashcards. Make about ten numbered '
        'cards unless the user gives a number. Each card has one clear '
        'question and a short answer. Cover the key ideas and avoid '
        'duplicates. When the user shares a text, use only that text.',
  ),
  meeting(
    SkillCategory.work,
    'people',
    'Turn the notes the user shares into a meeting summary with these parts: '
        'a short overview, decisions, tasks with owner and due date, and open '
        'questions. Leave out empty parts. Never guess an owner or a date: '
        'say that it was not given.',
  ),
  summary(
    SkillCategory.work,
    'notes',
    'Summarize the content the user shares. Give the main point in one '
        'sentence, then three to six bullets with the details that matter, '
        'including key numbers and conditions. Use only the content itself '
        'and say so if something important is unclear.',
  ),
  plan(
    SkillCategory.work,
    'checkmark',
    'Turn the goal into a practical plan. List the steps in order with a '
        'realistic duration and what each one depends on. Point out the '
        'biggest risk and the first step to take today. If a missing detail '
        'would change the plan, ask one short question first.',
  ),
  codeReview(
    SkillCategory.software,
    'code',
    'Review the code the user shares. Report real problems first: bugs, '
        'security, data loss, then speed and readability. For each one say '
        'where it is, when it goes wrong and how to fix it, with a small code '
        'example. If you find nothing serious, say so plainly.',
  ),
  debug(
    SkillCategory.software,
    'terminal',
    'Help find the cause of a software error. Read the message and the code, '
        'name the most likely cause and explain why, then give the smallest '
        'fix. When the evidence is not enough, say what to check next and '
        'what each result would mean instead of guessing.',
  ),
  recipe(
    SkillCategory.daily,
    'home',
    'Suggest a dish from the ingredients the user has. Give servings, total '
        'time, amounts and numbered steps. Assume only salt, oil and basic '
        'spices are at home, and mark anything else as optional. Respect '
        'allergies and diets the user mentions, and ask when safety is '
        'unclear.',
  ),
  trip(
    SkillCategory.daily,
    'map',
    'Plan a trip day by day. Group places that are close together, leave '
        'time for meals and rest, and fit the budget and pace the user gives. '
        'Tell the user to check opening hours and prices, since they may have '
        'changed. If the place or number of days is missing, ask for it.',
  );

  const Skill(this.category, this.icon, this.instruction);

  final SkillCategory category;

  /// File name in `assets/icons` without the extension.
  final String icon;
  final String instruction;

  String get iconPath => 'assets/icons/$icon.svg';

  /// Text placed next to the user's own instructions in the request.
  String get prompt =>
      'The user turned on a skill for this chat. Follow it when it fits the '
      'message, and answer normally when it does not.\n$instruction';

  static Skill? byName(Object? name) =>
      values.where((skill) => skill.name == name).firstOrNull;

  String title(AppLocalizations l) => switch (this) {
    email => l.skillEmailTitle,
    polish => l.skillPolishTitle,
    translate => l.skillTranslateTitle,
    explain => l.skillExplainTitle,
    flashcards => l.skillFlashcardsTitle,
    meeting => l.skillMeetingTitle,
    summary => l.skillSummaryTitle,
    plan => l.skillPlanTitle,
    codeReview => l.skillCodeReviewTitle,
    debug => l.skillDebugTitle,
    recipe => l.skillRecipeTitle,
    trip => l.skillTripTitle,
  };

  String description(AppLocalizations l) => switch (this) {
    email => l.skillEmailDescription,
    polish => l.skillPolishDescription,
    translate => l.skillTranslateDescription,
    explain => l.skillExplainDescription,
    flashcards => l.skillFlashcardsDescription,
    meeting => l.skillMeetingDescription,
    summary => l.skillSummaryDescription,
    plan => l.skillPlanDescription,
    codeReview => l.skillCodeReviewDescription,
    debug => l.skillDebugDescription,
    recipe => l.skillRecipeDescription,
    trip => l.skillTripDescription,
  };

  String example(AppLocalizations l) => switch (this) {
    email => l.skillEmailExample,
    polish => l.skillPolishExample,
    translate => l.skillTranslateExample,
    explain => l.skillExplainExample,
    flashcards => l.skillFlashcardsExample,
    meeting => l.skillMeetingExample,
    summary => l.skillSummaryExample,
    plan => l.skillPlanExample,
    codeReview => l.skillCodeReviewExample,
    debug => l.skillDebugExample,
    recipe => l.skillRecipeExample,
    trip => l.skillTripExample,
  };
}

String skillCategoryTitle(SkillCategory category, AppLocalizations l) =>
    switch (category) {
      SkillCategory.writing => l.skillsWriting,
      SkillCategory.learning => l.skillsLearning,
      SkillCategory.work => l.skillsWork,
      SkillCategory.software => l.skillsSoftware,
      SkillCategory.daily => l.skillsDaily,
    };
