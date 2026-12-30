import 'package:cortex/chat/screen/widgets/bottom/input/buttons.dart' show AddPhotoButton;
import 'package:cortex/chat/screen/appbar/appbar.dart';
import 'package:cortex/chat/screen/default/view.dart';
import 'package:cortex/chat/screen/widgets/chat_fade.dart';
import 'package:cortex/chat/screen/widgets/tiles.dart';
import 'package:cortex/app.dart';
import 'package:cortex/theme.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/notifications/introvert.dart';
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
import 'package:cortex/settings/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:cortex/chat/screen/widgets/chat_pull.dart';
import 'package:cortex/sheet_motion.dart';
import 'package:cortex/startup/welcome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

class _Models extends ChangeNotifier implements ModelService {
  @override
  bool hasModelInCache(String modelId) => true;

  @override
  ModelEntity getPreciseModelData(String modelId, {required String langCode}) =>
      ModelEntity.fromMap({
        'id': modelId.isEmpty ? 'cortex/auto' : modelId,
        'title': modelId.isEmpty ? 'Cortex' : modelId,
        'producer': 'Cortex',
        'type': 'online',
        'category': 'online',
      }, langCode);

  @override
  List<ModelEntity> getCachedModelsSync() => [];

  @override
  String getModelImagePath(ModelEntity model) => 'assets/icons/self.svg';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends ChangeNotifier implements ChatSessionProvider {
  @override
  String get modelId => 'cortex/auto';
  @override
  bool get isFluxMode => false;

  @override
  ModelEntity? get selectedModel => null;

  @override
  bool get isLocalModelLoaded => false;

  @override
  bool get isUserSubscribed => false;

  @override
  bool get isDynamicChat => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Introvert implements IntrovertNotificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}


class _User extends ChangeNotifier implements UserProvider {
  @override
  String get username => 'Mustafa';
  @override
  bool get isUserStateReady => true;
  @override
  bool get isAnonymous => true;
  @override
  SubscriptionEntitlement get subscription => SubscriptionEntitlement.none;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final register in [false, true]) {
    testWidgets('outside tap closes compact account panel (register=$register)', (t) async {
      final nav = GlobalKey<NavigatorState>();
      final motion = WelcomeMotion();
      addTearDown(motion.dispose);
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
      nav.currentState!.push(WelcomeRoute((_) => Welcome(
        motion: motion, registering: register, intro: '', invitation: '',
        form: const Text('Account'), busy: false,
      ), compact: true));
      await t.pumpAndSettle();
      await t.tap(find.text('Account'));
      await t.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      await t.tapAt(const Offset(120, 30));
      await t.pumpAndSettle();
      expect(find.text('Account'), findsNothing);
    });
  }

  testWidgets('right swipe reaches drawer, reversal and pointer cancel do nothing', (t) async {
    var drawer = 0;
    var actions = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: GestureDetector(
      onHorizontalDragStart: (_) => drawer++,
      child: ChatPull(
        bottom: 80, label: 'New',
        onNew: () => actions++,
        onSync: () async { actions++; return true; },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          children: const [Text('Short chat')],
        ),
      ),
    ))));
    const origin = Offset(320, 350);
    await t.dragFrom(origin, const Offset(165, 0));
    await t.pumpAndSettle();
    expect(drawer, 1);
    for (final step in [const Offset(-8, 0), const Offset(0, -8)]) {
      for (final cancel in [true, false]) {
        final gesture = await t.startGesture(origin);
        for (var i = 0; i < 24; i++) {
          await gesture.moveBy(step);
        }
        await t.pump();
        if (cancel) {
          await gesture.cancel();
        } else {
          await gesture.moveBy(step * -11);
          await gesture.up();
        }
        await t.pumpAndSettle();
        expect(actions, 0);
      }
    }
    expect(drawer, 1);
  });

  testWidgets('pull rewinds before history and tolerates small corrections', (t) async {
    final scroll = ScrollController(initialScrollOffset: 0);
    addTearDown(scroll.dispose);
    var opened = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ChatPull(
      bottom: 60, label: 'New', onNew: () => opened++, onSync: null,
      child: Builder(builder: (context) => ListView(
        controller: scroll,
        physics: ChatPull.physicsOf(context),
        children: const [SizedBox(height: 2000), Text('Last')],
      )),
    ))));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    final drag = await t.startGesture(const Offset(250, 480));
    Future<double> move(double dy) async {
      await drag.moveBy(Offset(0, dy));
      await t.pump();
      return t.getTopLeft(find.text('Last')).dy;
    }
    await move(-30);
    final partial = await move(-80);
    expect(await move(25), greaterThan(partial));
    expect(find.text('New'), findsOneWidget);
    expect(scroll.position.extentAfter, 0);
    expect(await move(-25), closeTo(partial, .1));
    final ready = await move(-36);
    final stretched = await move(-65);
    expect(stretched, lessThan(ready));
    expect(await move(-30), closeTo(stretched, .1));
    await move(59);
    await drag.up();
    await t.pump(const Duration(milliseconds: 210));
    await t.pumpAndSettle();
    expect(opened, 1);
  });

  for (final side in [false, true]) {
    testWidgets('release once at threshold, side=$side', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      const export = bool.fromEnvironment('EXPORT_PULL');
      if (export) {
        // Linux widget tests have no system emoji fallback by default.
        final emoji = await t.runAsync(() async {
          final file = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
          if (!await file.exists()) return null;
          return ByteData.sublistView(await file.readAsBytes());
        });
        if (emoji != null) {
          await (FontLoader('Noto Sans')..addFont(Future.value(emoji))).load();
        }
      }
      // Use the same line breaks and gesture hit targets with or without video export.
      for (final font in {
        'Inter': 'assets/fonts/inter/Inter-Regular.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
      }
      var calls = 0;
      final key = GlobalKey();
      final state = ValueNotifier(0);
      addTearDown(state.dispose);
      final fade = GlobalKey<ChatFadeState>();
      final focus = FocusNode();
      final text = TextEditingController();
      final scroll = ScrollController();
      addTearDown(focus.dispose);
      addTearDown(text.dispose);
      addTearDown(scroll.dispose);
      SharedPreferences.setMockInitialValues({});
      Preferences.instance.load(await SharedPreferences.getInstance());
      final loc = await AppLocalizations.delegate.load(const Locale('tr'));
      final previous = AppColors.currentTheme;
      AppColors.currentTheme = 'dark';
      addTearDown(() => AppColors.currentTheme = previous);
      final messages = [
        Message(text: 'Bugünkü planımı hatırlatır mısın?', isUserMessage: true, fromHistory: true),
        Message(text: 'Bugün üç görüşmen var.\n\n**09.00**   Ekip toplantısı\n\n**13.30**   Sunum provası\n\n**17.00**   Mentor görüşmesi', isUserMessage: false, fromHistory: true),
        Message(text: 'Sunum için ne hazırlamalıyım?', isUserMessage: true, fromHistory: true),
        Message(text: 'Cortex’in çevrimdışı çalıştığını kısa bir demoyla göster. Ardından son ayın indirme sayılarını paylaş.', isUserMessage: false, fromHistory: true),
      ];
      final conversation = ConversationProvider()..loadMessages(messages);
      addTearDown(conversation.dispose);
      void open() {
        fade.currentState!.replace(() {
          calls++;
          conversation.clearConversation();
          state.value = 1;
          focus.requestFocus();
        });
      }
      await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider('dark')),
          ChangeNotifierProvider<UserProvider>(create: (_) => _User()),
          ChangeNotifierProvider<ConversationProvider>.value(value: conversation),
          ChangeNotifierProvider<InputProvider>(create: (_) => InputProvider()),
          ChangeNotifierProvider<SpeechService>(create: (_) => _Speech()),
          ChangeNotifierProvider<VoiceService>(create: (_) => _Voice()),
          ChangeNotifierProvider<ChatSessionProvider>(create: (_) => _Session()),
          ChangeNotifierProvider<ModelService>(create: (_) => _Models()),
          ChangeNotifierProvider<InternetProvider>(create: (_) => _Internet()),
          Provider<IntrovertNotificationService>(create: (_) => _Introvert()),
          Provider<CreditsManager>.value(value: CreditsManager.instance),
        ],
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: Cortex.themeFor('dark'),
          builder: (context, child) => RepaintBoundary(key: key, child: child),
          home: Scaffold(
            backgroundColor: AppColors.background,
            extendBodyBehindAppBar: true,
            appBar: Appbar(onNewChat: open),
            body: Stack(children: [
              Positioned.fill(child: ChatFade(key: fade,
                child: ValueListenableBuilder<int>(valueListenable: state, builder: (context, value, _) =>
                  value == 1 ? const ChatEmptyState(bottomPadding: 76) : ChatPull(
                    bottom: 76, label: loc.newChat, onNew: open,
                    onSync: () async {
                      calls++;
                      await Future<void>.delayed(const Duration(milliseconds: 1350));
                      conversation.loadMessages([...messages,
                        Message(text: 'Demoyu ilk sıraya aldım.', isUserMessage: true, fromHistory: true)]);
                      state.value = 2;
                      return true;
                    },
                    child: Tiles.buildMessagesList(
                      context: context, messages: conversation.messages,
                      scrollController: scroll, isEditingMode: false,
                      editingMessageIndex: null, modelId: 'cortex/auto',
                      onStop: () {}, onEdit: (_) {}, onReport: (_) {},
                      onRegenerate: (_, {String? newModelId}) {}, bottomPadding: 76,
                    ),
                  )))),
              Align(alignment: Alignment.bottomCenter, child: InputField(
            localizations: loc,
            isDynamicChatMode: false,
            isLimitExceeded: false,
            controller: text,
            textFieldFocusNode: focus,
            onSend: () async {},
            onApplyEditedMessage: () async {},
            isPhotoLoading: false,
            isSending: false,
            isPremiumModel: false,
            isSubscribed: false,
            userTier: SubscriptionTier.free,
            isStorageSufficient: true,
            totalCredits: 0,
            isServerSideModel: true,
            onStop: () {},
            canHandleImage: false,
            modelMissing: false,
            onCancelEditing: () {},

              )),
            ]),
          ),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull);
      final plus = t.getTopRight(find.byType(AddPhotoButton));
      expect(t.getTopLeft(find.text('Sor')).dx - plus.dx,
          closeTo(InputFieldState.buttonGap, .5));
      Future<void> frame(int i) async {
        await t.pump(const Duration(milliseconds: 33));
        if (!export) return;
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/pull/${side ? "left" : "up"}-$i.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      // Start inside the list, below the message actions and above the composer.
      const from = Offset(285, 708);
      final step = side ? const Offset(-4, 0) : const Offset(0, -4);
      await t.dragFrom(from, step * 14);
      await t.pump(const Duration(milliseconds: 400));
      expect(calls, 0);
      final gesture = await t.startGesture(from);
      for (var i = 0; i < 144; i++) {
        if (i >= 12 && i < 57) await gesture.moveBy(step);
        if (i == 66) {
          expect(calls, 0);
          await gesture.up();
        }
        await frame(i);
        if (i == 60 && side) {
          expect(t.getRect(find.byKey(const ValueKey('sync-edge'))),
              const Rect.fromLTWH(387, 0, 3, 844));
        }
        if (!side && (i == 69 || i == 76)) {
          final fadeWidget = t.widget<FadeTransition>(find.descendant(
            of: find.byType(ChatFade), matching: find.byType(FadeTransition)).first);
          expect(fadeWidget.opacity.value, inExclusiveRange(0, 1));
          expect(state.value, i == 69 ? 0 : 1);
        }
        if (i == 72 && !side) expect(state.value, 1);
        if (i == 125 && side) expect(find.byKey(const ValueKey('sync-edge')), findsNothing);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      expect(calls, 1);
      expect(state.value, side ? 2 : 1);
    });
  }
}
