import 'package:cortex/settings/preferences.dart';
// main.dart
//
// Entry point and global bootstrapping for Cortex.
// - Initializes Firebase, Crashlytics, messaging, time zones, and orientation.
// - Performs a lightweight bootstrap (onboarding state, initial auth state, theme).
// - Wires up all core, settings, chat and library providers.
// - Hosts the root [Cortex] widget and [AppLifecycleManager].
//

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/app.dart';
import 'package:cortex/crash_report.dart';
import 'package:cortex/device_orientation.dart';
import 'package:cortex/screen.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/settings/providers/actions.dart';
import 'package:cortex/settings/providers/general.dart';
import 'package:cortex/settings/services/auth.dart';
import 'package:cortex/settings/services/profile.dart';
import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:dio_smart_retry/dio_smart_retry.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:cortex/startup/splash.dart';

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_widget/home_widget.dart'
    if (dart.library.html) 'package:cortex/platform/home_widget_stub.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart' show databaseFactoryFfiWeb;

import 'axon/inbox/logic/general.dart';
import 'arts/provider.dart';
import 'roleplay/provider.dart';

import 'package:cortex/rag/storage.dart';
import 'package:cortex/rag/ingestion.dart';
import 'package:cortex/rag/retrieval.dart';
import 'package:cortex/rag/injector.dart';
import 'package:cortex/rag/chat.dart';
import 'package:cortex/rag/provider.dart';

import 'chat/providers/conversation.dart';
import 'chat/providers/input.dart';
import 'chat/providers/session.dart';
import 'chat/providers/memory.dart';
import 'chat/services/api.dart';
import 'chat/services/context.dart';
import 'chat/services/database.dart';
import 'chat/services/offline.dart';
import 'chat/services/read.dart';
import 'chat/services/voice_catalog.dart';
import 'chat/services/regenerate.dart';
import 'chat/services/response.dart';
import 'chat/services/scroll.dart';
import 'chat/services/select.dart';
import 'chat/services/send.dart';
import 'chat/services/background.dart';
import 'chat/services/speech.dart';
import 'chat/services/stop.dart';
import 'chat/services/voice.dart';
import 'funds/backend.dart';
import 'initialization.dart';
import 'internet.dart';
import 'language.dart';
import 'library/backend/data/repository.dart';
import 'library/backend/data/service.dart';
import 'library/backend/data/image.dart';
import 'library/backend/download/download.dart';
import 'library/providers/catalog.dart';
import 'library/providers/local.dart';
import 'lifecycle.dart';
import 'sheet_motion.dart';
import 'login/welcome_account.dart';
import 'news/service.dart';
import 'notifications/extrovert.dart';
import 'notifications/introvert.dart';
import 'theme.dart';
import 'sync/controller.dart';
import 'chat/services/tools.dart';

/// Global keys used across the app.
///
/// [mainScreenKey] lets services (like [AppLifecycleManager]) trigger
/// actions on the main screen (e.g., start a new conversation).
final GlobalKey<MainScreenState> mainScreenKey = GlobalKey<MainScreenState>();

/// Global navigator key to allow navigation from services without BuildContext.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// FlutterDownloader callback entry point.
/// This must be a top-level function and annotated with `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
void downloadCallback(String id, int status, int progress) {
  final SendPort? sendPort = IsolateNameServer.lookupPortByName(
    'downloader_send_port',
  );
  sendPort?.send(<dynamic>[id, status, progress]);
}

/// Simple provider to track the currently selected bottom navigation tab.
class TabProvider with ChangeNotifier {
  int _selectedIndex = 0;

  int get selectedIndex => _selectedIndex;

  void setSelectedIndex(int index) {
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }
}

/// Data returned from the initial bootstrap phase.
class BootstrapResult {
  final AppStatus initialStatus;
  final String initialTheme;
  final String? initialLanguageCode;
  final String initialModelId; // [NEW]
  final String initialModelTitle; // [NEW] Cached title
  final String? initialUserDataJson;

  BootstrapResult({
    required this.initialStatus,
    required this.initialTheme,
    required this.initialLanguageCode,
    required this.initialModelId,
    required this.initialModelTitle,
    this.initialUserDataJson,
  });
}

/// Performs all pre-UI bootstrapping:
/// - Firebase initialization
/// - Crashlytics + global error wiring
/// - FCM background handler registration
/// - Reading onboarding + auth status
/// - Choosing initial theme
/// - Orientation lock
class AppBootstrap {
  static Future<BootstrapResult> init() async {
    final stopwatch = Stopwatch()..start();
    final displayViews = WidgetsBinding.instance.platformDispatcher.views;
    final logicalDisplaySize = displayViews.isEmpty ||
            displayViews.first.devicePixelRatio <= 0
        ? Size.zero
        : displayViews.first.physicalSize /
            displayViews.first.devicePixelRatio;

    // Register AI tools here (moved out of the gatekeeper's post-frame path)
    // so the splash's first animated frames start with an uncontended frame.
    ToolRegistry.initialize();

    // 1. Initialize Firebase, FlutterDownloader, and SharedPreferences concurrently.
    // This significantly reduces cold start time by not waiting sequentially.
    SharedPreferences? prefs;
    try {
      await Future.wait([
        // Web needs explicit options (no google-services/plist integration);
        // io platforms resolve their app natively.
        Firebase.initializeApp(
          options: kIsWeb ? DefaultFirebaseOptions.web : null,
        ).then((_) async {
          // Install providers before Firestore, auth, or callable traffic starts.
          // Activation configures the SDK; it does not wait for attestation.
          // Web/desktop do not have production Firebase configuration here.
          if (!kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS)) {
            try {
              await FirebaseAppCheck.instance.activate(
                providerAndroid: kDebugMode
                    ? const AndroidDebugProvider()
                    : const AndroidPlayIntegrityProvider(),
                providerApple: kDebugMode
                    ? const AppleDebugProvider()
                    : const AppleAppAttestWithDeviceCheckFallbackProvider(),
              );
            } catch (_) {
              // Enforcement is a separate rollout. Keep startup usable if
              // provider installation fails; never log tokens or use debug
              // attestation as a production fallback.
              debugPrint('[AppBootstrap] App Check activation failed.');
            }
          }
          try {
            FirebaseFirestore.instance.settings = const Settings(
              persistenceEnabled: true,
              cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
            );
          } catch (e) {
            debugPrint("Firestore settings warning: $e");
          }
        }),
        // Web: flutter_downloader has no web implementation and its stub
        // initialize() throws UnimplementedError.
        if (!kIsWeb)
          FlutterDownloader.initialize(debug: kDebugMode, ignoreSsl: true),
        SharedPreferences.getInstance().then((p) => prefs = p),
        SystemChrome.setPreferredOrientations(
          preferredDeviceOrientations(logicalDisplaySize),
        ),
        ModelImageCache.loadPaths(),
      ]);
    } catch (e) {
      debugPrint("[AppBootstrap] Initialization warning: $e");
    }

    if (prefs == null) {
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (e) {
        debugPrint("[AppBootstrap] SharedPreferences fallback failed: $e");
        rethrow;
      }
    }
    final SharedPreferences activePrefs = prefs!;
    Preferences.instance.load(activePrefs);
    await Preferences.instance.syncPreview();

    // 2. Wire Crashlytics.
    FlutterError.onError = (FlutterErrorDetails details) {
      final String exceptionAsString = details.exception.toString();

      bool isNetworkNoise = exceptionAsString.contains("SocketException") ||
          exceptionAsString.contains("ClientException") ||
          exceptionAsString.contains("No route to host") ||
          exceptionAsString.contains("Connection failed") ||
          exceptionAsString.contains("NetworkImage") ||
          exceptionAsString.contains("Invalid image data") ||
          exceptionAsString.contains("DioException");

      if (isNetworkNoise) {
        debugPrint(
            "Ignored Network/Image Error in FlutterError: $exceptionAsString");
        return;
      }

      reportFlutterError(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      final String errorString = error.toString();

      if (errorString.contains("System process kill detected") ||
          errorString.contains("DeadSystemException") ||
          errorString.contains("DeadSystemRuntimeException")) {
        return true;
      }

      if (errorString.contains("SocketException") ||
          errorString.contains("No route to host") ||
          errorString.contains("Invalid image data") ||
          errorString.contains("DioException")) {
        debugPrint(
            "Ignored Network/Image Error in PlatformDispatcher: $errorString");
        return true;
      }

      reportError(error, stack);
      return true;
    };

    // 3. Register background message handler.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Web: flutter_downloader has no web implementation, so initialize() was
    // skipped above and registerCallback would assert "plugin not
    // initialized".
    if (!kIsWeb) {
      FlutterDownloader.registerCallback(downloadCallback);
    }

    // 5. Bypass Auth Check for Splash/Onboarding.
    AppStatus initialStatus;
    try {
      final initialUser = FirebaseAuth.instance.currentUser;
      if (initialUser == null) {
        initialStatus =
            AppStatus.initializing; // Let AppInitializer attempt anonymous login
      } else {
        initialStatus = AppStatus.ready;
      }
    } catch (e) {
      // No resolvable default Firebase app (e.g. a web target without web
      // options). Do not fail bootstrap here; the AppInitializer attempts
      // anonymous login and falls back to the login screen when it cannot.
      debugPrint('[AppBootstrap] Auth session unavailable: $e');
      initialStatus = AppStatus.initializing;
    }

    // 6. Determine Theme.
    final savedTheme = activePrefs.getString('selectedTheme');
    final String initialTheme = savedTheme ??
        (PlatformDispatcher.instance.platformBrightness == Brightness.dark
            ? 'dark'
            : 'light');

    final String? savedLanguage = activePrefs.getString('language_code');

    // 7. Determine Initial Model (Optimistic) [NEW]
    // The key 'cortex' is defined in ChatSessionProvider as _prefDefaultModelKey
    // FIX: Filter out internal/system IDs (like 'trash') that should never be
    // loaded as an initial session model. Fall back to cortex/auto instead.
    const invalidModelIds = {'trash', 'recycle', 'delete', 'bin'};
    final String savedModelId =
        activePrefs.getString('cortex') ?? 'cortex/auto';
    final String initialModelId =
        invalidModelIds.contains(savedModelId) ? 'cortex/auto' : savedModelId;
    final String initialModelTitle = invalidModelIds.contains(savedModelId)
        ? ''
        : (activePrefs.getString('cortex_title') ?? '');

    // 8. Preload User Data for synchronous startup (Fixes Guest flash)
    final String? initialUserDataJson =
        activePrefs.getString('cached_user_data');

    debugPrint(
        "[AppBootstrap] Finished in ${stopwatch.elapsedMilliseconds}ms. Status: $initialStatus");
    stopwatch.stop();

    return BootstrapResult(
      initialStatus: initialStatus,
      initialTheme: initialTheme,
      initialLanguageCode: savedLanguage,
      initialModelId: initialModelId,
      initialModelTitle: initialModelTitle,
      initialUserDataJson: initialUserDataJson,
    );
  }
}

/// Application entry point.
///
/// Keeps the main setup ultra-light:
/// - Ensures widgets binding
/// - Lets the OS release its static launch screen on the first Flutter frame
/// - Defers bootstrap until after the first animated splash frames are due
/// - Boots the [AppGatekeeper], which does the heavy lifting via a FutureBuilder.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // PERFORMANCE: a large number of unguarded debugPrint calls in hot paths
  // ship console I/O in release builds, where it costs frame time (visible
  // on web) with zero dev value. Silence them in release only — debug and
  // profile keep full logging.
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Web: sqflite runs through the ffi-web factory (IndexedDB-backed). Set it
  // once before any database is opened; the rest of the sqflite code is
  // unchanged (see the sqflite_common_ffi_web docs).
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  // PERFORMANCE: Highly restrictive image caching for 1GB RAM devices.
  // We limit the cache to 50 images or 30MB, whichever comes first, to prevent OOM errors.
  PaintingBinding.instance.imageCache.maximumSize = 50;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 30 * 1024 * 1024;
  _tuneImageCacheForDevice();

  runApp(const AppGatekeeper());
}

/// Relaxes the image cache on capable hardware so gallery/library browsing
/// does not thrash the 50-entry/30MB ceiling (constant evictions + decodes
/// are felt as scroll stutter). Runs after the safe defaults above, keeps
/// the restrictive setting on low-RAM devices, and is best-effort: any
/// channel failure leaves the defaults in place.
Future<void> _tuneImageCacheForDevice() async {
  int ramMB = kIsWeb ? 4096 : 1024;
  if (!kIsWeb) {
    try {
      ramMB = await const MethodChannel('com.vertex.cortex/memory')
              .invokeMethod<int>('getDeviceMemory') ??
          1024;
    } catch (_) {
      // Channel unavailable (desktop/test): assume the safe low default.
    }
  }

  final cache = PaintingBinding.instance.imageCache;
  if (ramMB >= 6000) {
    cache.maximumSize = 1000;
    cache.maximumSizeBytes = 200 * 1024 * 1024;
  } else if (ramMB >= 3000) {
    cache.maximumSize = 500;
    cache.maximumSizeBytes = 100 * 1024 * 1024;
  } else if (ramMB >= 2000) {
    cache.maximumSize = 200;
    cache.maximumSizeBytes = 60 * 1024 * 1024;
  }
  // Below 2GB: keep the 1GB-device defaults set above.
}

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
        // Debug builds skip the welcome/sign-in gate and go straight in.
        if (!nav.canPop() && init.status == AppStatus.ready &&
            !kDebugMode &&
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

/// Core app-wide providers: networking, localization, connectivity, auth,
/// models, initialization, notifications, theming, and storage helpers.
List<SingleChildWidget> _buildCoreProviders(
  AppStatus initialStatus,
  String initialTheme,
  String? initialLanguageCode,
  String? initialUserDataJson,
) {
  return <SingleChildWidget>[
    // Global Dio instance with Smart Retry.
    Provider<Dio>(
      create: (_) {
        final dio = createFulcrumHttp(
          BaseOptions(
            connectTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 30),
          ),
        );

        dio.interceptors.add(
          RetryInterceptor(
            dio: dio,
            logPrint: (Object msg) => debugPrint('[DioRetry-Global] $msg'),
            retries: 5,
            retryDelays: const <Duration>[
              Duration(seconds: 1),
              Duration(seconds: 3),
              Duration(seconds: 5),
              Duration(seconds: 7),
              Duration(seconds: 9),
            ],
          ),
        );

        return dio;
      },
    ),

    // Locale & connectivity.
    ChangeNotifierProvider<LocaleProvider>(
      create: (_) {
        final provider = LocaleProvider();
        if (initialLanguageCode != null) {
          provider.setLocale(Locale(initialLanguageCode));
        }
        return provider;
      },
    ),
    ChangeNotifierProvider<InternetProvider>(
      create: (_) => InternetProvider(),
    ),

    // Published voice list plus this device's choice. Loaded eagerly so the
    // settings row and voice mode agree from the first frame.
    ChangeNotifierProvider<VoiceCatalogProvider>(
      create: (_) => VoiceCatalogProvider()..load(),
    ),

    // User data & credits.
    ChangeNotifierProvider<UserProvider>(
      create: (_) {
        Map<String, dynamic>? initialData;
        if (initialUserDataJson != null) {
          try {
            initialData = jsonDecode(initialUserDataJson);
          } catch (e) {
            debugPrint("Error decoding initial user data: $e");
          }
        }
        return UserProvider(initialData: initialData);
      },
    ),
    Provider<CreditsManager>.value(
      value: CreditsManager.instance,
    ),

    // Auth & notifications.
    Provider<AuthService>(
      create: (_) => AuthService(),
    ),
    Provider<ExtrovertNotificationService>(
      create: (_) => ExtrovertNotificationService(
        navigatorKey: navigatorKey,
        mainScreenKey: mainScreenKey,
      ),
    ),
    Provider<IntrovertNotificationService>(
      create: (_) => IntrovertNotificationService(navigatorKey: navigatorKey),
    ),

    // Model repository + service.
    Provider<ModelRepository>(
      create: (BuildContext context) => ModelRepository(
        dio: context.read<Dio>(),
      ),
    ),
    ChangeNotifierProvider<ModelService>(
      create: (BuildContext context) => ModelService(
        repository: context.read<ModelRepository>(),
      ),
    ),

    // App initializer orchestrates startup + auth + lifecycle gatekeeping.
    ChangeNotifierProvider<AppInitializer>(
      create: (BuildContext context) => AppInitializer(
        initialStatus: initialStatus,
        authService: context.read<AuthService>(),
        modelService: context.read<ModelService>(),
        extrovertNotificationService:
            context.read<ExtrovertNotificationService>(),
        introvertNotificationService:
            context.read<IntrovertNotificationService>(),
        internetProvider: context.read<InternetProvider>(),
        userProvider: context.read<UserProvider>(),
      ),
    ),

    // News service depends on AppInitializer + Dio + connectivity.
    ChangeNotifierProxyProvider3<AppInitializer, Dio, InternetProvider,
        NewsService>(
      create: (BuildContext context) => NewsService(
        appInitializer: context.read<AppInitializer>(),
        dio: context.read<Dio>(),
        internetProvider: context.read<InternetProvider>(),
      ),
      update: (
        BuildContext _,
        AppInitializer appInit,
        Dio dio,
        InternetProvider internet,
        NewsService? previous,
      ) {
        final service = previous ??
            NewsService(
              appInitializer: appInit,
              dio: dio,
              internetProvider: internet,
            );
        service.updateDependencies(
          appInitializer: appInit,
          dio: dio,
          internetProvider: internet,
        );
        return service;
      },
    ),

    // Downloads, theming, tab navigation, database, and banners.
    ChangeNotifierProvider<FileDownloadHelper>(
      create: (_) => FileDownloadHelper(),
    ),
    ChangeNotifierProvider<ThemeProvider>(
      create: (_) => ThemeProvider(initialTheme),
    ),
    ChangeNotifierProvider<TabProvider>(
      create: (_) => TabProvider(),
    ),
    Provider<DbHelper>(
      create: (_) => DbHelper(),
    ),

    ChangeNotifierProxyProvider<IntrovertNotificationService, FundsBackend>(
      create: (BuildContext context) => FundsBackend(
        userProvider: context.read<UserProvider>(),
      ),
      update: (
        BuildContext context,
        IntrovertNotificationService notificationService,
        FundsBackend? previous,
      ) {
        final backend = previous ?? FundsBackend();
        backend.setNotificationService(notificationService);
        return backend;
      },
    ),
  ];
}

/// Settings-related providers (profile, general settings and actions).
List<SingleChildWidget> _buildSettingsProviders() {
  return <SingleChildWidget>[
    Provider<ProfileService>(
      create: (_) => ProfileService(),
    ),
    ChangeNotifierProxyProvider2<InternetProvider, UserProvider,
        SettingsGeneralProvider>(
      create: (BuildContext context) => SettingsGeneralProvider(
        authService: context.read<AuthService>(),
        profileService: context.read<ProfileService>(),
        notificationService: context.read<IntrovertNotificationService>(),
        userProvider: context.read<UserProvider>(),
      ),
      update: (
        BuildContext context,
        InternetProvider internetProvider,
        UserProvider userProvider,
        SettingsGeneralProvider? previous,
      ) {
        final provider = previous ??
            SettingsGeneralProvider(
              authService: context.read<AuthService>(),
              profileService: context.read<ProfileService>(),
              notificationService: context.read<IntrovertNotificationService>(),
              userProvider: userProvider,
            );
        provider.updateConnectivity(internetProvider);
        provider.onUserProviderUpdate();
        return provider;
      },
    ),
    ChangeNotifierProvider<SettingsActionProvider>(
      create: (BuildContext context) => SettingsActionProvider(
        authService: context.read<AuthService>(),
        profileService: context.read<ProfileService>(),
        notificationService: context.read<IntrovertNotificationService>(),
        appInitializer: context.read<AppInitializer>(),
        internetProvider: context.read<InternetProvider>(),
      ),
    ),
  ];
}

/// Chat and model-library providers:
/// - Model catalog + local state
/// - Chat session + conversation + input
/// - Recent models, API, scroll, dynamic chat
/// - Response, context, offline, selection, read, send, stop, regenerate
List<SingleChildWidget> _buildChatAndLibraryProviders(String initialModelId,
    String initialModelTitle, String? initialLanguageCode) {
  return <SingleChildWidget>[
    // Inbox, Model catalog and local state.
    ChangeNotifierProvider<InboxViewModel>(
      create: (BuildContext context) {
        final vm = InboxViewModel(
          modelService: context.read<ModelService>(),
          notificationService: context.read<IntrovertNotificationService>(),
        );

        final langCode = context.read<LocaleProvider>().locale.languageCode;
        scheduleMicrotask(() => vm.initialize(langCode));

        return vm;
      },
    ),
    ChangeNotifierProvider<ModelCatalogProvider>(
      create: (_) => ModelCatalogProvider(),
    ),
    ChangeNotifierProvider<DownloadedModelsManager>(
      create: (_) => DownloadedModelsManager(),
    ),
    ChangeNotifierProvider<ArtsProvider>(
      create: (_) => ArtsProvider(),
    ),
    ChangeNotifierProvider<RoleplayProvider>(
      create: (_) => RoleplayProvider(),
    ),

    ChangeNotifierProxyProvider<ModelCatalogProvider, ModelLocalStateProvider>(
      create: (BuildContext context) {
        final provider = ModelLocalStateProvider();
        provider.initialize(context: context);
        return provider;
      },
      update: (
        BuildContext context,
        ModelCatalogProvider catalog,
        ModelLocalStateProvider? local,
      ) {
        final localState = local ?? ModelLocalStateProvider();
        localState.update(catalog.allModels);
        return localState;
      },
    ),

    // Chat session.
    ChangeNotifierProxyProvider4<UserProvider, ModelService,
        ModelLocalStateProvider, LocaleProvider, ChatSessionProvider>(
      create: (BuildContext context) => ChatSessionProvider(
        modelService: context.read<ModelService>(),
        initialModelId: initialModelId,
        initialModelTitle: initialModelTitle,
        initialLocale: initialLanguageCode != null
            ? Locale(initialLanguageCode)
            : const Locale('en'),
      ),
      update: (
        BuildContext _,
        UserProvider user,
        ModelService modelService,
        ModelLocalStateProvider local,
        LocaleProvider localeProvider,
        ChatSessionProvider? previous,
      ) {
        // Note: We don't re-pass initialModelId on update because the session preserves state itself.
        final session = previous ??
            ChatSessionProvider(
              modelService: modelService,
              initialModelId: initialModelId,
              initialModelTitle: initialModelTitle,
              initialLocale: initialLanguageCode != null
                  ? Locale(initialLanguageCode)
                  : const Locale('en'),
            );
        session.setDependencies(local);
        session.setLocale(localeProvider.locale);

        if (user.userData != null) {
          session.updateUserData(user.userData!);
        }
        return session;
      },
    ),

    // Cloud sync: binds the per-account chat database on every auth change
    // and runs delta syncs. Created eagerly so the binding happens at startup.
    ChangeNotifierProvider<SyncController>(
      create: (_) => SyncController()..start(),
      lazy: false,
    ),

    // Conversation + input.
    ChangeNotifierProvider<ConversationProvider>(
      create: (_) => ConversationProvider(),
    ),
    ChangeNotifierProvider<InputProvider>(
      create: (_) => InputProvider(),
    ),
    ChangeNotifierProvider<UserMemoryProvider>(
      create: (_) => UserMemoryProvider(),
    ),
    ChangeNotifierProvider<BackgroundTaskService>(
      create: (_) => BackgroundTaskService(),
    ),

    // Core chat services.
    Provider<ApiService>(
      create: (_) => ApiService(),
    ),
    Provider<ScrollService>(
      create: (_) => ScrollService(),
    ),

    Provider<ResponseService>(
      create: (BuildContext context) => ResponseService(
        conversationProvider: context.read<ConversationProvider>(),
        scrollService: context.read<ScrollService>(),
      ),
    ),
    Provider<ContextService>(
      create: (BuildContext context) => ContextService(
        memory: context.read<UserMemoryProvider>(),
        conversationProvider: context.read<ConversationProvider>(),
        modelService: context.read<ModelService>(),
      ),
    ),
    Provider<RagStorageService>(
      create: (_) => RagStorageService(),
    ),
    Provider<RagIngestionService>(
      create: (BuildContext context) =>
          RagIngestionService(storage: context.read<RagStorageService>()),
    ),
    Provider<RetrievalEngine>(
      create: (BuildContext context) =>
          Bm25RetrievalEngine(storage: context.read<RagStorageService>()),
    ),
    Provider<RagContextInjector>(
      create: (_) => RagContextInjector(),
    ),
    Provider<RagChatService>(
      create: (BuildContext context) => RagChatService(
        retrievalEngine: context.read<RetrievalEngine>(),
        ingestion: context.read<RagIngestionService>(),
        storage: context.read<RagStorageService>(),
        injector: context.read<RagContextInjector>(),
      ),
    ),
    ChangeNotifierProvider<RagProvider>(
      create: (BuildContext context) => RagProvider(
        storage: context.read<RagStorageService>(),
        ingestion: context.read<RagIngestionService>(),
      ),
    ),
    Provider<OfflineService>(
      create: (BuildContext context) => OfflineService(
        responseService: context.read<ResponseService>(),
        sessionProvider: context.read<ChatSessionProvider>(),
        modelService: context.read<ModelService>(),
        contextService: context.read<ContextService>(),
        ragChat: context.read<RagChatService>(),
      ),
    ),
    ProxyProvider4<ChatSessionProvider, ConversationProvider, ModelService,
        ModelLocalStateProvider, SelectionService>(
      update: (BuildContext context, session, conversation, modelService,
              localState, previous) =>
          previous ??
          SelectionService(
            sessionProvider: session,
            conversationProvider: conversation,
            modelService: modelService,
            localStateProvider: localState,
          ),
    ),
    Provider<ReadService>(
      create: (BuildContext context) => ReadService(
        sessionProvider: context.read<ChatSessionProvider>(),
        conversationProvider: context.read<ConversationProvider>(),
        modelService: context.read<ModelService>(),
        backgroundTaskService: context.read<BackgroundTaskService>(),
      ),
    ),
    // Speech and Voice services
    ChangeNotifierProvider<SpeechService>(
      create: (_) => SpeechService(),
    ),
    ChangeNotifierProxyProvider<SpeechService, VoiceService>(
      create: (context) =>
          VoiceService(speechService: context.read<SpeechService>()),
      update: (context, speech, previous) =>
          previous ?? VoiceService(speechService: speech),
    ),

    Provider<SendService>(
      create: (BuildContext context) => SendService(
        sessionProvider: context.read<ChatSessionProvider>(),
        conversationProvider: context.read<ConversationProvider>(),
        inputProvider: context.read<InputProvider>(),
        apiService: context.read<ApiService>(),
        contextService: context.read<ContextService>(),
        scrollService: context.read<ScrollService>(),
        offlineService: context.read<OfflineService>(),
        modelService: context.read<ModelService>(),
        voiceService: context.read<VoiceService>(),
        userMemoryProvider: context.read<UserMemoryProvider>(),
        backgroundTaskService: context.read<BackgroundTaskService>(),
        ragChat: context.read<RagChatService>(),
      ),
    ),
    Provider<StopService>(
      create: (BuildContext context) => StopService(
        conversationProvider: context.read<ConversationProvider>(),
        sessionProvider: context.read<ChatSessionProvider>(),
        apiService: context.read<ApiService>(),
        offlineService: context.read<OfflineService>(),
        modelService: context.read<ModelService>(),
      ),
    ),
    Provider<RegenerateService>(
      create: (BuildContext context) => RegenerateService(
        conversationProvider: context.read<ConversationProvider>(),
        stopService: context.read<StopService>(),
        sendService: context.read<SendService>(),
        scrollService: context.read<ScrollService>(),
      ),
    ),
  ];
}
