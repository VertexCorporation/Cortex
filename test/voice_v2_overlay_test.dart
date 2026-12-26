import 'package:cortex/sheet.dart';
// Voice entry owns the composer; orb taps only change presentation.

import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:cortex/design.dart';
import 'package:cortex/theme.dart' show AppColors;

import 'package:cortex/chat/providers/conversation.dart';
import 'package:cortex/chat/services/send.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/providers/input.dart';
import 'package:cortex/chat/providers/session.dart';
import 'package:cortex/chat/services/speech.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:cortex/chat/services/flow.dart';
import 'package:cortex/chat/screen/widgets/voice.dart';
import 'package:cortex/chat/screen/widgets/voice_orb.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/buttons.dart';
import 'package:cortex/chat/screen/widgets/bottom/input/input.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/entity.dart';
import 'package:cortex/internet.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/main.dart' show navigatorKey;
import 'package:cortex/funds/funds.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:cortex/server/subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

part 'voice_v2_overlay/orb.dart';
part 'voice_v2_overlay/fullscreen.dart';
part 'voice_v2_overlay/fixtures.dart';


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

class _OverlayVoice extends ChangeNotifier implements VoiceService {
  _OverlayVoice(
    this._state, {
    this.transcript = '',
    this.exhausted = false,
    this.activeSession = true,
  });
  final bool exhausted;
  final bool activeSession;
  final VoiceState _state;

  /// Non-empty only in the no-text test — proves the overlay ignores it.
  final String transcript;

  int toggleFlowCalls = 0;
  int stopSessionCalls = 0;
  int startSessionCalls = 0;
  Completer<void>? pendingStop;
  @override
  void setFlowMode(bool enabled) {}
  @override
  void configureFlow({
    required FutureOr<void> Function(
      FlowParticipant participant,
      String modelId,
    )
    onFlowTurn,
    required List<String> modelIds,
    List<String?>? voiceIds,
    VoidCallback? onAssistantInterrupted,
  }) {}
  @override
  Future<void> startSession({
    DateTime? tappedAt,
    BuildContext? context,
    required String locale,
    required Function(String) onFinalSentence,
    String? systemPrompt,
    String? greeting,
  }) async {
    startSessionCalls++;
  }

  int startListeningCalls = 0;
  @override
  void startListening({BuildContext? context}) {
    startListeningCalls++;
  }

  @override
  VoiceState get state => _state;
  @override
  bool get voiceLimitReached => exhausted;

  @override
  void toggleFlowMode() {
    toggleFlowCalls++;
  }

  @override
  Future<void> stopSession({
    bool resetState = true,
    VoiceEndReason reason = VoiceEndReason.user,
  }) async {
    stopSessionCalls++;
    await pendingStop?.future;
  }

  @override
  bool get isSessionActive => activeSession;
  @override
  bool get isFlowActive => false;
  @override
  bool get isFlowMode => false;
  @override
  int get currentFlowAgentIndex => 0;
  @override
  VoiceEndReason? get lastEndReason => null;
  @override
  int? get remainingVoiceSeconds => 240;
  @override
  String get liveTranscript => transcript;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends ChangeNotifier implements ChatSessionProvider {
  @override
  Locale getLocale() => const Locale('en');
  @override
  ModelEntity? get selectedModel => null;
  @override
  bool get isFluxMode => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpOverlay(
  WidgetTester tester, {
  required InputProvider input,
  required _OverlayVoice voice,
  required ValueNotifier<double> panelHeight,
  required bool active,
  VoidCallback? onExited,
  NavigatorObserver? observer,
  UserProvider? user,
  double textScale = 1,
  Duration initialPump = const Duration(milliseconds: 400),
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<InputProvider>.value(value: input),
        ChangeNotifierProvider<VoiceService>.value(value: voice),
        ChangeNotifierProvider<ChatSessionProvider>(create: (_) => _Session()),
        ChangeNotifierProvider<SpeechService>(create: (_) => _Speech()),
        if (user != null)
          ChangeNotifierProvider<UserProvider>.value(value: user),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [?observer],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Stack(
            children: [
              // Composer stand-in pinned to the bottom whose height matches
              // the panel notifier the orb anchors to.
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: panelHeight.value,
                  color: Colors.amber,
                ),
              ),
              VoiceSessionOverlay(
                active: active,
                panelHeight: panelHeight,
                bottomSafe: 0,
                onExited: onExited ?? () {},
              ),
            ],
          ),
        ),
      ),
    ),
  );
  // The orb's ticker animates forever — pump a fixed window, never settle.
  await tester.pump(initialPump);
}

void main() {
  testWidgets(
    'voice button morphs before audio teardown completes and X cancels entry',
    (tester) async {
      final input = InputProvider();
      final voice = _OverlayVoice(VoiceState.listening, activeSession: true);
      voice.pendingStop = Completer<void>();
      addTearDown(input.dispose);
      await _pumpComposerVoice(tester, input: input, voice: voice);
      await tester.tap(find.byKey(const ValueKey('voice_chat')));
      expect(input.isVoiceModeActive, isTrue);
      expect(input.isVoiceOverlayExpanded, isFalse);
      await tester.pump();
      // Establish the post-frame animation ticker, then advance its clock.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey('flow_icon')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('voice_exit')).hitTestable(),
        findsOneWidget,
      );
      final opacity = tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byKey(const ValueKey('composer_capsule')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      expect(opacity, lessThan(1));
      expect(voice.startSessionCalls, 0);
      await tester.tap(find.byKey(const ValueKey('voice_exit')));
      voice.pendingStop!.complete();
      await tester.pumpAndSettle();
      expect(input.isVoiceModeActive, isFalse);
      expect(voice.startSessionCalls, 0);
      expect(find.byKey(const ValueKey('plus_icon')), findsOneWidget);
    },
  );

  test(
    'cached allowance never blocks a new session before the server responds',
    () {
      tz.initializeTimeZones();
      final user = _VoiceUser(
        60,
        VoiceUsage(day: VoiceUsage.todayIstanbulKey(), consumedSeconds: 60),
      );
      final stopped = _OverlayVoice(VoiceState.idle, activeSession: false);
      expect(voiceAllowanceExhausted(stopped, user), isFalse);
      expect(
        voiceAllowanceExhausted(_OverlayVoice(VoiceState.listening), user),
        isFalse,
      );
      expect(
        voiceAllowanceExhausted(stopped, _VoiceUser(null, const VoiceUsage())),
        isFalse,
      );
      expect(
        voiceAllowanceExhausted(
          stopped,
          _VoiceUser(
            60,
            const VoiceUsage(day: '2000-01-01', consumedSeconds: 60),
          ),
        ),
        isFalse,
      );
      expect(
        voiceAllowanceExhausted(stopped, _VoiceUser(0, const VoiceUsage())),
        isFalse,
      );
      expect(
        voiceAllowanceExhausted(
          _OverlayVoice(VoiceState.failed, exhausted: true),
          user,
        ),
        isTrue,
      );
    },
  );

  testWidgets('exhausted orb glides purple and opens Plus without retrying', (
    tester,
  ) async {
    final input = InputProvider()..setVoiceModeActive(true);
    final voice = _OverlayVoice(
      VoiceState.failed,
      exhausted: true,
      activeSession: false,
    );
    final height = ValueNotifier<double>(80);
    final observer = _Routes();
    addTearDown(input.dispose);
    addTearDown(height.dispose);
    await _pumpOverlay(
      tester,
      input: input,
      voice: voice,
      panelHeight: height,
      active: true,
      observer: observer,
    );
    final orb = tester.widget<VoiceOrb>(find.byType(VoiceOrb));
    final before = orb.controller.colorACurrent;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(orb.controller.colorACurrent, isNot(before));
    expect(orb.controller.phase, VoiceOrbPhase.subdued);
    await tester.tap(find.byType(VoiceOrb));
    expect(voice.startListeningCalls, 0);
    expect(input.isVoiceOverlayExpanded, isFalse);
    final route = observer.last as ModalBottomSheetRoute;
    final body = route.builder(tester.element(find.byType(VoiceOrb)));
    final page = (body as CortexPanelBody).child;
    expect(page, isA<FundsScreen>());
    expect((page as FundsScreen).initialPlanType, 'plus');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('exhausted upgrade routing is tier-correct', () {
    // Free → Plus, Plus → Pro, Pro → Ultra: always the NEXT plan up.
    expect(voiceUpgradePlanType(SubscriptionTier.free), 'plus');
    expect(voiceUpgradePlanType(SubscriptionTier.plus), 'pro');
    expect(voiceUpgradePlanType(SubscriptionTier.pro), 'ultra');
    // Ultra has nothing above it: no redirect at all — the exhausted orb's
    // purple visual is the whole affordance.
    expect(voiceUpgradePlanType(SubscriptionTier.ultra), isNull);
  });

  testWidgets('exhausted Plus orb opens Pro (never their own plan)', (
    tester,
  ) async {
    final input = InputProvider()..setVoiceModeActive(true);
    final voice = _OverlayVoice(
      VoiceState.failed,
      exhausted: true,
      activeSession: false,
    );
    final height = ValueNotifier<double>(80);
    final observer = _Routes();
    addTearDown(input.dispose);
    addTearDown(height.dispose);
    await _pumpOverlay(
      tester,
      input: input,
      voice: voice,
      panelHeight: height,
      active: true,
      observer: observer,
      user: _TieredVoiceUser(SubscriptionTier.plus),
    );
    await tester.tap(find.byType(VoiceOrb));
    expect(voice.startListeningCalls, 0);
    expect(input.isVoiceOverlayExpanded, isFalse);
    final route = observer.last as ModalBottomSheetRoute;
    final body = route.builder(tester.element(find.byType(VoiceOrb)));
    final page = (body as CortexPanelBody).child;
    expect(page, isA<FundsScreen>());
    // The sheet pre-selects the plan ABOVE the one the user holds.
    expect((page as FundsScreen).initialPlanType, 'pro');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('exhausted Ultra orb opens nothing (no plan above it)', (
    tester,
  ) async {
    final input = InputProvider()..setVoiceModeActive(true);
    final voice = _OverlayVoice(
      VoiceState.failed,
      exhausted: true,
      activeSession: false,
    );
    final height = ValueNotifier<double>(80);
    final observer = _Routes();
    addTearDown(input.dispose);
    addTearDown(height.dispose);
    await _pumpOverlay(
      tester,
      input: input,
      voice: voice,
      panelHeight: height,
      active: true,
      observer: observer,
      user: _TieredVoiceUser(SubscriptionTier.ultra),
    );
    // The observer's last route BEFORE the tap is the MaterialApp's own
    // initial route; the tap must leave it untouched.
    final initialRoute = observer.last;
    await tester.tap(find.byType(VoiceOrb));
    // No route was pushed and no retry fired: Ultra has nothing to upgrade
    // to, so the tap stays on the exhausted orb's purple visual.
    expect(observer.last, same(initialRoute));
    expect(voice.startListeningCalls, 0);
    expect(input.isVoiceOverlayExpanded, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  _registerOrb();

  _registerFullscreen();

}
