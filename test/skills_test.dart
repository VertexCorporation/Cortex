import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:cortex/skills/scope.dart';
import 'package:cortex/skills/selection.dart';
import 'package:cortex/skills/sheet.dart';
import 'package:cortex/skills/skills.dart';
import 'dart:io';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/input.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/subscription.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
class _Speech extends ChangeNotifier implements SpeechService {
  @override
  bool get isListening => false;
  @override
  bool get isDeviceSupported => true;
  @override
  double get soundLevel => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Voice extends ChangeNotifier implements VoiceService {
  @override
  VoiceState get state => VoiceState.idle;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends ChangeNotifier implements ChatSessionProvider {
  _Session({this.localModelLoaded = false});

  final bool localModelLoaded;

  @override
  ModelEntity? get selectedModel => null;
  @override
  bool get isLocalModelLoaded => localModelLoaded;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpComposer(
  WidgetTester tester, {
  required InputProvider input,
  required TextEditingController text,
  required FocusNode focus,
  _Session? session,
  bool isServerSideModel = true,
  Future<void> Function()? onSend,
}) async {
  final loc = await AppLocalizations.delegate.load(const Locale('en'));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<InputProvider>.value(value: input),
      ChangeNotifierProvider<SpeechService>(create: (_) => _Speech()),
      ChangeNotifierProvider<VoiceService>(create: (_) => _Voice()),
      ChangeNotifierProvider<ChatSessionProvider>(
          create: (_) => session ?? _Session(localModelLoaded: true)),
      ChangeNotifierProvider<InternetProvider>(create: (_) => _Internet()),
      Provider<CreditsManager>.value(value: CreditsManager.instance),
    ],
    child: MaterialApp(
      // The RAG status chip (and other composer chrome) resolves localized
      // strings through the delegates, so the test app must register them.
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: InputField(
            localizations: loc,
            isDynamicChatMode: false,
            isLimitExceeded: false,
            controller: text,
            textFieldFocusNode: focus,
            onSend: onSend ?? () async {},
            onApplyEditedMessage: () async {},
            isPhotoLoading: false,
            isSending: false,
            isPremiumModel: false,
            isSubscribed: false,
            userTier: SubscriptionTier.free,
            isStorageSufficient: true,
            totalCredits: 0,
            isServerSideModel: isServerSideModel,
            onStop: () {},
            canHandleImage: false,
            modelMissing: false,
            onCancelEditing: () {},
          ),
        ),
      ),
    ),
  ));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every instruction passes the prompt firewall and has an icon', () {
    for (final skill in Skill.values) {
      expect(
        PromptFirewall.sanitizeCustomInstruction(skill.prompt),
        skill.prompt,
        reason: skill.name,
      );
      expect(File(skill.iconPath).existsSync(), isTrue, reason: skill.iconPath);
    }
  });

  test('skills are off for media, characters and study modes', () {
    expect(skillsFit(ChatInputMode.none, null), isTrue);
    expect(skillsFit(ChatInputMode.featureReasoning, null), isTrue);
    expect(skillsFit(ChatInputMode.offline, null), isTrue);
    for (final mode in [
      ChatInputMode.imageGeneration,
      ChatInputMode.videoGeneration,
      ChatInputMode.audioGeneration,
      ChatInputMode.musicGeneration,
      ChatInputMode.study,
      ChatInputMode.quiz,
    ]) {
      expect(skillsFit(mode, null), isFalse, reason: mode.name);
    }
  });

  test('each chat keeps its own skill, also when its first message is sent', () {
    final chat = ConversationProvider();
    final input = InputProvider(chat);
    addTearDown(chat.dispose);
    addTearDown(input.dispose);

    input.selectSkill(Skill.email);
    input.adoptSkill('a');
    chat.setConversationContext('a', 'A');
    expect(input.skill, Skill.email);
    input.clearAfterSend();
    expect(input.skill, Skill.email);

    chat.clearConversation();
    expect(input.skill, isNull, reason: 'a new chat starts without one');
    chat.setConversationContext('b', 'B');
    expect(input.skill, isNull);
    input.selectSkill(Skill.debug);
    chat.setConversationContext('a', 'A');
    expect(input.skill, Skill.email);
    input.selectSkill(null);
    expect(input.skill, isNull);
    expect(input.skillFor('b'), Skill.debug);
    input.resetForLogout();
    expect(input.skillFor('b'), isNull);
  });

  test('picking a skill leaves an image mode but keeps offline', () {
    final input = InputProvider();
    addTearDown(input.dispose);
    input.setFeatureMode(ChatInputMode.imageGeneration);
    input.selectSkill(Skill.plan);
    expect(input.featureMode, ChatInputMode.none);
    input.setFeatureMode(ChatInputMode.offline);
    input.selectSkill(Skill.trip);
    expect(input.featureMode, ChatInputMode.offline);
  });

  test('choices survive a restart per account, except temporary chats', () async {
    final first = SkillSelection();
    await first.load('alice');
    first.select('a', Skill.recipe);
    first.select('flux:temporary', Skill.debug);
    first.select(null, Skill.plan);
    await pumpEventQueue();

    final restarted = SkillSelection();
    // Chosen before the storage has been read.
    final loading = restarted.load('alice');
    restarted.select('b', Skill.trip);
    await loading;
    await pumpEventQueue();
    expect(restarted.of('a'), Skill.recipe);
    expect(restarted.of('b'), Skill.trip);
    expect(restarted.of('flux:temporary'), isNull);
    expect(restarted.of(null), isNull);

    await restarted.load('bob');
    expect(restarted.of('a'), isNull);

    final again = SkillSelection();
    await again.load('alice');
    expect((again.of('a'), again.of('b')), (Skill.recipe, Skill.trip));
  });

  test('damaged or unknown stored values are ignored', () async {
    SharedPreferences.setMockInitialValues({
      'skills_v1_alice': '{"a":"removedSkill","b":"email"}',
      'skills_v1_bob': 'not json',
    });
    final skills = SkillSelection();
    await skills.load('alice');
    expect((skills.of('a'), skills.of('b')), (null, Skill.email));
    await skills.load('bob');
    expect(skills.of('b'), isNull);
  });

  testWidgets('a slash opens the skills, and the chip shows and removes one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '/');
    await tester.pumpAndSettle();
    expect(find.byType(SkillsSheet), findsOneWidget);

    final search = find.descendant(
      of: find.byType(SkillsSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No skills found'), findsOneWidget);
    await tester.enterText(search, 'email');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write an email'));
    await tester.pumpAndSettle();
    expect(find.text('Ask my manager for Friday off.'), findsOneWidget);
    await tester.tap(find.text('Use in chat'));
    await tester.pumpAndSettle();

    expect(input.skill, Skill.email);
    expect(text.text, isEmpty, reason: 'the slash was only a shortcut');
    expect(find.byType(InputChip), findsOneWidget);

    input.setFeatureMode(ChatInputMode.imageGeneration);
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    input.clearFeatureMode();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(input.skill, isNull);
    expect(find.byType(InputChip), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dismissing the sheet keeps the slash and changes nothing', (
    tester,
  ) async {
    final input = InputProvider();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(input.dispose);
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await _pumpComposer(tester, input: input, text: text, focus: focus);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '/');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(SkillsSheet), findsNothing);
    expect(text.text, '/');
    expect(input.skill, isNull);
  });

  testWidgets('the sheet fits a small screen with large text in all languages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(locale),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const Scaffold(body: SkillsSheet()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey(Skill.email)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });
}
