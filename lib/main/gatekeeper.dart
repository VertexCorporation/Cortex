part of '../main.dart';

/// Top-level widget responsible for:
/// - Running the bootstrap once
/// - Building the provider tree
/// - Injecting [AppLifecycleManager] into [Cortex].
class AppGatekeeper extends StatefulWidget {
  const AppGatekeeper({super.key});

  @override
  State<AppGatekeeper> createState() => _AppGatekeeperState();
}

class _AppGatekeeperState extends State<AppGatekeeper> {
  Future<BootstrapResult>? _bootstrapFuture;
  bool _animationComplete = false;
  bool _startupReady = false;
  bool _bootstrapFailed = false;
  bool _splashGone = false;
  bool _showingWelcome = false;
  final _sheets = SheetBackObserver();

  Future<void> _finishSplash() async {
    if (!mounted || _animationComplete) return;
    final nav = navigatorKey.currentState;
    if (!_bootstrapFailed && nav != null && !nav.canPop()) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted || !nav.mounted) return;
        final user = FirebaseAuth.instance.currentUser;
        final init = nav.context.read<AppInitializer>();
        if (!nav.canPop() && init.status == AppStatus.ready &&
            (user == null || user.isAnonymous) &&
            prefs.getBool('has_completed_onboarding') != true) {
          final route = WelcomeRoute((_) => const WelcomeAccount());
          void checkGate() {
            if (!route.isActive || init.status == AppStatus.ready) return;
            if (init.status == AppStatus.maintenance || init.status == AppStatus.updateRequired) {
              nav.removeRoute(route);
            }
          }
          nav.push(route);
          init.addListener(checkGate);
          setState(() {
            _showingWelcome = true;
            _animationComplete = _splashGone = true;
          });
          try {
            await route.popped;
            if (init.status == AppStatus.ready || init.status == AppStatus.needsVerification) {
              unawaited(prefs.setBool('has_completed_onboarding', true));
            }
            await route.completed;
          } finally {
            init.removeListener(checkGate);
            if (mounted) setState(() => _showingWelcome = false);
          }
          return;
        }
      } catch (error) {
        debugPrint('Welcome unavailable: ${error.runtimeType}');
      }
    }
    if (mounted) setState(() => _animationComplete = true);
  }
  StreamSubscription<Uri?>? _widgetClickSubscription;
  Uri? _pendingWidgetUri;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_sheets);
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      _widgetClickSubscription = HomeWidget.widgetClicked.listen(_queueWidgetUri);
      unawaited(
        HomeWidget.initiallyLaunchedFromHomeWidget()
            .then(_queueWidgetUri)
            .catchError((Object _) {}),
      );
    }
    // The splash starts animating on the first post-frame callback. Bootstrap
    // work (Firebase, App Check, storage) competes for the platform main
    // thread, so it starts one frame later: the first animated splash frames
    // get a clean runway and visible motion begins sooner.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _bootstrapFuture = AppBootstrap.init();
          _bootstrapFuture!.then(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (mounted) setState(() => _bootstrapFailed = true);
            },
          );
        });
      });
      // Reduced motion has no animation ticker to request the next frame.
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void _ready() {
    if (mounted && !_startupReady) setState(() => _startupReady = true);
    _dispatchPendingWidgetUri();
  }

  void _queueWidgetUri(Uri? uri) {
    if (uri == null || uri.scheme != 'cortex' ||
        !uri.queryParameters.containsKey('homeWidget')) {
      return;
    }
    _pendingWidgetUri = uri;
    _dispatchPendingWidgetUri();
  }

  Future<void> _dispatchPendingWidgetUri() async {
    for (var attempt = 0; attempt < 20; attempt++) {
      if (!mounted || _pendingWidgetUri == null) return;
      await WidgetsBinding.instance.endOfFrame;
      final main = mainScreenKey.currentState;
      final uri = _pendingWidgetUri;
      if (!_startupReady || main == null || uri == null) continue;
      _pendingWidgetUri = null;
      if (uri.host == 'tasks') {
        main.openTasksScreen();
      } else if (uri.host == 'chat') {
        main.startNewConversation(autoFocus: true);
      }
      return;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_sheets);
    _widgetClickSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduce-motion users skip the crossfade, matching the instant handoff
    // the splash itself uses for them.
    final bool reduceMotion = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    final Duration fadeDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 420);
    return MediaQuery.fromView(
      view: View.of(context),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF0A0A0A)),
            // The real application UI fades in underneath while the splash
            // fades out: a true crossfade between two Flutter layers, with no
            // blank or intermediate frame in between.
            AnimatedOpacity(
              opacity: _animationComplete ? 1 : 0,
              duration: _showingWelcome ? Duration.zero : fadeDuration,
              curve: Curves.ease,
              child: FutureBuilder<BootstrapResult>(
                future: _bootstrapFuture,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<BootstrapResult> snapshot,
                    ) {
                      if (snapshot.connectionState == ConnectionState.done) {
                        if (snapshot.hasError) {
                          // A minimal, non-crashing UI for bootstrap errors.
                          return MaterialApp(
                            home: Scaffold(
                              body: Center(
                                child: Text(
                                  'Bootstrap error: ${snapshot.error}',
                                ),
                              ),
                            ),
                          );
                        }

                        final bootstrap = snapshot.data!;

                        return MultiProvider(
                          providers: <SingleChildWidget>[
                            ..._buildCoreProviders(
                              bootstrap.initialStatus,
                              bootstrap.initialTheme,
                              bootstrap.initialLanguageCode,
                              bootstrap.initialUserDataJson,
                            ),
                            ..._buildSettingsProviders(),
                            ..._buildChatAndLibraryProviders(
                              bootstrap.initialModelId,
                              bootstrap.initialModelTitle,
                              bootstrap.initialLanguageCode,
                            ),
                          ],
                          child: Cortex(
                            sheetObserver: _sheets,
                            navigatorKey: navigatorKey,
                            startupScreen: AppLifecycleManager(
                              onStartupReady: _ready,
                              startupVisible:
                                  !_splashGone || !_startupReady || _showingWelcome,
                            ),
                          ),
                        );
                      }

                      return const SizedBox.shrink();
                    },
              ),
            ),
            if (!_splashGone)
              AnimatedOpacity(
                opacity: _animationComplete ? 0 : 1,
                duration: fadeDuration,
                curve: Curves.ease,
                onEnd: () {
                  if (_animationComplete && !_splashGone && mounted) {
                    setState(() => _splashGone = true);
                  }
                },
                child: CortexStartupSplash(
                  ready: _startupReady || _bootstrapFailed,
                  onComplete: _finishSplash,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
