import 'package:cortex/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';

enum SkillCategory { writing, learning, work, software, daily, custom }

/// Longest instruction accepted from an imported skill.
const skillMaxInstruction = 4000;

/// A ready-made or imported set of instructions the user can turn on for a
/// chat.
///
/// [id] is stored on the device with the chat, so never rename a built-in
/// value. [instruction] goes to the model and stays in English; keep built-in
/// instructions short, since one is sent with every message while it is on.
@immutable
class Skill {
  const Skill._(
    this.id,
    this.category,
    this.icon,
    this.instruction, {
    this.customTitle,
    this.customDescription,
    this.source,
  });

  /// A skill imported from GitHub. Its text is shown to the user before use
  /// and still passes [PromptFirewall] at send time.
  factory Skill.imported({
    required String id,
    required String title,
    required String description,
    required String instruction,
    required String source,
  }) => Skill._(
    id,
    SkillCategory.custom,
    'world',
    instruction,
    customTitle: title,
    customDescription: description,
    source: source,
  );

  final String id;
  final SkillCategory category;

  /// File name in `assets/icons` without the extension.
  final String icon;
  final String instruction;
  final String? customTitle;
  final String? customDescription;

  /// The link this skill was imported from; null for built-in skills.
  final String? source;

  bool get custom => category == SkillCategory.custom;
  String get name => id;
  String get iconPath => 'assets/icons/$icon.svg';

  static const _prefix =
      'The user turned on a skill for this chat. Follow it when it fits the '
      'message, and answer normally when it does not.';

  static String wrap(String instruction) => '$_prefix\n$instruction';

  /// Text placed next to the user's own instructions in the request.
  String get prompt => wrap(instruction);

  static const email = Skill._(
    'email',
    SkillCategory.writing,
    'mail',
    'Write a complete email with a subject line, a fitting greeting and a '
        'closing. Match the tone to the relationship and keep it as short as '
        'the purpose allows. Do not make up names, dates or facts: leave a '
        'clear placeholder in brackets instead. When the user asks for a '
        'change, return the whole updated email.',
  );
  static const polish = Skill._(
    'polish',
    SkillCategory.writing,
    'edit',
    'Improve the text the user shares. Fix spelling, grammar and awkward '
        'sentences, and keep its meaning, language and voice. Return the full '
        'improved text first, then list the most important changes in at most '
        'three short bullets.',
  );
  static const translate = Skill._(
    'translate',
    SkillCategory.writing,
    'language',
    'Translate the text the user shares. If the target language is unclear, '
        'translate into the language the user writes in, or ask. Prefer '
        'natural phrasing over word for word, and keep the tone, names, '
        'numbers and formatting. Return only the translation, plus one short '
        'note when a phrase has no close equivalent.',
  );
  static const explain = Skill._(
    'explain',
    SkillCategory.learning,
    'study',
    'Explain the topic to someone new to it. Start with the main idea in one '
        'or two plain sentences, then use an everyday example, then add the '
        'details step by step. Define any technical term when it first '
        'appears. End with one short question that checks understanding.',
  );
  static const flashcards = Skill._(
    'flashcards',
    SkillCategory.learning,
    'copy',
    'Turn the topic or text into study flashcards. Make about ten numbered '
        'cards unless the user gives a number. Each card has one clear '
        'question and a short answer. Cover the key ideas and avoid '
        'duplicates. When the user shares a text, use only that text.',
  );
  static const meeting = Skill._(
    'meeting',
    SkillCategory.work,
    'people',
    'Turn the notes the user shares into a meeting summary with these parts: '
        'a short overview, decisions, tasks with owner and due date, and open '
        'questions. Leave out empty parts. Never guess an owner or a date: '
        'say that it was not given.',
  );
  static const summary = Skill._(
    'summary',
    SkillCategory.work,
    'notes',
    'Summarize the content the user shares. Give the main point in one '
        'sentence, then three to six bullets with the details that matter, '
        'including key numbers and conditions. Use only the content itself '
        'and say so if something important is unclear.',
  );
  static const plan = Skill._(
    'plan',
    SkillCategory.work,
    'checkmark',
    'Turn the goal into a practical plan. List the steps in order with a '
        'realistic duration and what each one depends on. Point out the '
        'biggest risk and the first step to take today. If a missing detail '
        'would change the plan, ask one short question first.',
  );
  static const codeReview = Skill._(
    'code',
    SkillCategory.software,
    'code',
    'Review the code the user shares. Report real problems first: bugs, '
        'security, data loss, then speed and readability. For each one say '
        'where it is, when it goes wrong and how to fix it, with a small code '
        'example. If you find nothing serious, say so plainly.',
  );
  static const debug = Skill._(
    'debug',
    SkillCategory.software,
    'terminal',
    'Help find the cause of a software error. Read the message and the code, '
        'name the most likely cause and explain why, then give the smallest '
        'fix. When the evidence is not enough, say what to check next and '
        'what each result would mean instead of guessing.',
  );
  static const recipe = Skill._(
    'recipe',
    SkillCategory.daily,
    'home',
    'Suggest a dish from the ingredients the user has. Give servings, total '
        'time, amounts and numbered steps. Assume only salt, oil and basic '
        'spices are at home, and mark anything else as optional. Respect '
        'allergies and diets the user mentions, and ask when safety is '
        'unclear.',
  );
  static const trip = Skill._(
    'trip',
    SkillCategory.daily,
    'map',
    'Plan a trip day by day. Group places that are close together, leave '
        'time for meals and rest, and fit the budget and pace the user gives. '
        'Tell the user to check opening hours and prices, since they may have '
        'changed. If the place or number of days is missing, ask for it.',
  );

  static const values = [
    email,
    polish,
    translate,
    explain,
    flashcards,
    meeting,
    summary,
    plan,
    codeReview,
    debug,
    recipe,
    trip,
  ];

  static Skill? byName(Object? name) =>
      values.where((skill) => skill.id == name).firstOrNull;

  static Skill? byId(String? id) =>
      id == null ? null : values.where((skill) => skill.id == id).firstOrNull;

  String title(AppLocalizations l) => custom
      ? (customTitle ?? id)
      : switch (id) {
          'email' => l.skillEmailTitle,
          'polish' => l.skillPolishTitle,
          'translate' => l.skillTranslateTitle,
          'explain' => l.skillExplainTitle,
          'flashcards' => l.skillFlashcardsTitle,
          'meeting' => l.skillMeetingTitle,
          'summary' => l.skillSummaryTitle,
          'plan' => l.skillPlanTitle,
          'codeReview' => l.skillCodeReviewTitle,
          'debug' => l.skillDebugTitle,
          'recipe' => l.skillRecipeTitle,
          _ => l.skillTripTitle,
        };

  String description(AppLocalizations l) => custom
      ? (customDescription ?? '')
      : switch (id) {
          'email' => l.skillEmailDescription,
          'polish' => l.skillPolishDescription,
          'translate' => l.skillTranslateDescription,
          'explain' => l.skillExplainDescription,
          'flashcards' => l.skillFlashcardsDescription,
          'meeting' => l.skillMeetingDescription,
          'summary' => l.skillSummaryDescription,
          'plan' => l.skillPlanDescription,
          'codeReview' => l.skillCodeReviewDescription,
          'debug' => l.skillDebugDescription,
          'recipe' => l.skillRecipeDescription,
          _ => l.skillTripDescription,
        };

  String example(AppLocalizations l) => custom
      ? ''
      : switch (id) {
          'email' => l.skillEmailExample,
          'polish' => l.skillPolishExample,
          'translate' => l.skillTranslateExample,
          'explain' => l.skillExplainExample,
          'flashcards' => l.skillFlashcardsExample,
          'meeting' => l.skillMeetingExample,
          'summary' => l.skillSummaryExample,
          'plan' => l.skillPlanExample,
          'codeReview' => l.skillCodeReviewExample,
          'debug' => l.skillDebugExample,
          'recipe' => l.skillRecipeExample,
          _ => l.skillTripExample,
        };

  @override
  bool operator ==(Object other) => other is Skill && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Skill($id)';
}

/// Short, readable form of an imported skill's GitHub source link, for
/// example `github.com/owner/repo/path` instead of the full raw file URL.
String shortSkillSource(String source) {
  final uri = Uri.tryParse(source.trim());
  if (uri == null) return source;
  final host = uri.host.toLowerCase();
  final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  List<String> withoutFile(List<String> path) {
    if (path.isNotEmpty && path.last.toLowerCase() == 'skill.md') {
      return path.sublist(0, path.length - 1);
    }
    return path;
  }

  if (host == 'raw.githubusercontent.com' && parts.length >= 4) {
    final rest = withoutFile(parts.sublist(3));
    return [
      'github.com',
      parts[0],
      parts[1],
      ...rest,
    ].join('/');
  }
  if (host == 'github.com' || host == 'www.github.com') {
    if (parts.length < 2) return source;
    final repo = parts[1].endsWith('.git')
        ? parts[1].substring(0, parts[1].length - 4)
        : parts[1];
    final rest = parts.length >= 5 &&
            (parts[2] == 'blob' || parts[2] == 'tree')
        ? withoutFile(parts.sublist(4))
        : const <String>[];
    return ['github.com', parts[0], repo, ...rest].join('/');
  }
  return source;
}

String skillCategoryTitle(SkillCategory category, AppLocalizations l) =>
    switch (category) {
      SkillCategory.writing => l.skillsWriting,
      SkillCategory.learning => l.skillsLearning,
      SkillCategory.work => l.skillsWork,
      SkillCategory.software => l.skillsSoftware,
      SkillCategory.daily => l.skillsDaily,
      SkillCategory.custom => l.skillsCustom,
    };
