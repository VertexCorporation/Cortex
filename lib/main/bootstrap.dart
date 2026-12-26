part of '../main.dart';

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
            "Ignored Network/Image Error in FlutterError");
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
    final initialTheme = AppColors.themeDefinitions.containsKey(savedTheme)
        ? savedTheme!
        : 'system';
    AppColors.currentTheme = ThemeProvider.resolve(initialTheme);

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
