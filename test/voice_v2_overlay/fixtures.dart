part of '../voice_v2_overlay_test.dart';

class _Internet extends ChangeNotifier implements InternetProvider {
  @override
  bool get isConnected => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The composer-side pump for the voice-lock contract (field read-only,
/// mic hidden, controls crossfaded). Mirrors the harness of
/// composer_feature_state_test.dart.
Future<void> _pumpComposerVoice(
  WidgetTester tester, {
  required InputProvider input,
  _OverlayVoice? voice,
  FocusNode? composerFocus,
}) async {
  final loc = await AppLocalizations.delegate.load(const Locale('en'));
  final text = TextEditingController();
  final focus = composerFocus ?? FocusNode();
  addTearDown(text.dispose);
  if (composerFocus == null) addTearDown(focus.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<InputProvider>.value(value: input),
        ChangeNotifierProvider<SpeechService>(create: (_) => _Speech()),
        ChangeNotifierProvider<VoiceService>.value(
          value: voice ?? _OverlayVoice(VoiceState.listening),
        ),
        ChangeNotifierProvider<ChatSessionProvider>(create: (_) => _Session()),
        ChangeNotifierProvider<InternetProvider>(create: (_) => _Internet()),
        Provider<CreditsManager>.value(value: CreditsManager.instance),
        ChangeNotifierProvider<ConversationProvider>(
          create: (_) => _Conversation(),
        ),
        Provider<SendService>(create: (_) => _Send()),
      ],
      child: MaterialApp(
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
              onSend: () async {},
              onApplyEditedMessage: () async {},
              isPhotoLoading: false,
              isSending: false,
              isPremiumModel: false,
              isSubscribed: false,
              userTier: SubscriptionTier.free,
              isStorageSufficient: true,
              totalCredits: 100,
              isServerSideModel: true,
              onStop: () {},
              canHandleImage: false,
              modelMissing: false,
              onCancelEditing: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Routes extends NavigatorObserver {
  Route<dynamic>? last;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    last = route;
  }
}

class _VoiceUser extends ChangeNotifier implements UserProvider {
  _VoiceUser(this.allowance, this.usage);
  final int? allowance;
  final VoiceUsage usage;
  @override
  CreditLimits get creditLimits =>
      CreditLimits(dailyGrant: 0, debtFloor: 0, voiceDailySeconds: allowance);
  @override
  VoiceUsage get voiceUsage => usage;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A user whose ACTIVE subscription tier is [tier] — for the tier-correct
/// upgrade-routing tests. Lifetime + active keeps `effectiveTier` equal to
/// the nominal tier (see SubscriptionEntitlement.effectiveTier).
class _TieredVoiceUser extends _VoiceUser {
  _TieredVoiceUser(this.tier) : super(60, const VoiceUsage());
  final SubscriptionTier tier;
  @override
  SubscriptionEntitlement get subscription => SubscriptionEntitlement(
    tier: tier,
    mode: SubscriptionMode.lifetime,
    status: SubscriptionStatus.active,
  );
}

class _Conversation extends ChangeNotifier implements ConversationProvider {
  @override
  List<Message> get messages => [];
  @override
  bool get isWaitingForResponse => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Send implements SendService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
