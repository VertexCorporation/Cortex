part of '../main.dart';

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
      lazy: false,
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
      create: (context) => InputProvider(context.read<ConversationProvider>()),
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
