import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_wrappers.dart';
import '../../cache.dart';
import 'transaction_guard.dart';
import '../../internet.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/introvert.dart';
import '../../server/subscription.dart';
import '../../server/user.dart';

import 'store_catalog.dart';

part 'receipt.dart';

part 'offer.dart';

part 'products.dart';

part 'purchase.dart';

part 'verification.dart';

part 'user.dart';

part 'testgrants.dart';

class FundsBackend with ChangeNotifier {
  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'europe-west1');
  final FirebaseCrashlytics _crashlytics = FirebaseCrashlytics.instance;

  /// The shared owner of the `users/{uid}` snapshot — the backend attaches to
  /// it instead of opening its own Firestore listener.
  final UserProvider? _userProvider;

  StreamSubscription<List<PurchaseDetails>>? _purchaseStreamSubscription;
  StreamSubscription<User?>? _authSubscription;

  bool _isLoading = true;
  bool _isPurchasePending = false;
  bool _isRestoringPurchases = false;
  bool _restoreAttemptSawPurchase = false;
  int _restoreAttempt = 0;
  Timer? _restoreResultTimer;
  final TransactionGuard _verificationGuard = TransactionGuard();
  String? _errorMessage;
  List<ProductDetails> _products = [];
  SubscriptionEntitlement _subscription = SubscriptionEntitlement.none;

  bool _initialized = false;
  bool _disposed = false;

  int? _specialOfferExpiresAt;
  bool _isSpecialOfferActive = false;
  bool _isSpecialOfferEligible = false;

  bool get isLoading => _isLoading;

  bool get isPurchasePending =>
      _isPurchasePending || _verificationGuard.isBusy;

  bool get isRestoringPurchases => _isRestoringPurchases;

  String? get errorMessage => _errorMessage;

  bool get hasError => _errorMessage != null;

  List<ProductDetails> get allProducts => _products;

  List<ProductDetails> get subscriptionProducts =>
      _products.where((p) => _subscriptionIds.contains(p.id)).toList();

  /// The user's current subscription entitlement (free when none).
  SubscriptionEntitlement get subscription => _subscription;

  /// Product ID of the active subscription, used by the store upgrade flow.
  String? get activeSubscriptionProductId => _subscription.productId;

  bool get isSpecialOfferActive => _isSpecialOfferActive;

  bool get isSpecialOfferEligible => _isSpecialOfferEligible;

  bool get shouldShowSpecialOfferEntryPoint {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return false;
    return !_subscription.isPaid &&
        (_isSpecialOfferActive || _isSpecialOfferEligible);
  }

  int? get specialOfferExpiresAt => _specialOfferExpiresAt;

  bool get hasFreeTrial {
    List<ProductDetails> productsToCheck = _products;
    if (productsToCheck.isEmpty) {
      final cachedProducts =
          CacheService.get<List<ProductDetails>>(CacheKey.premiumProducts);
      if (cachedProducts != null) {
        productsToCheck = cachedProducts;
      }
    }

    if (productsToCheck.isEmpty) return false;

    try {
      final proMonthly =
          productsToCheck.firstWhere((p) => p.id == monthlySubscriptionPro);
      if (getTrialInfo(proMonthly) != null) return true;
    } catch (_) {}
    try {
      final proAnnual =
          productsToCheck.firstWhere((p) => p.id == annualSubscriptionPro);
      if (getTrialInfo(proAnnual) != null) return true;
    } catch (_) {}
    return false;
  }

  bool get isWelcomeOffer {
    final user = _auth.currentUser;
    if (user?.metadata.creationTime == null) return true;
    final daysSinceCreation =
        DateTime.now().difference(user!.metadata.creationTime!).inDays;
    return daysSinceCreation < 7;
  }

  static const String _logName = 'FundsBackend';
  static const String monthlySubscriptionPlus = 'vertex_ai_monthly_sub';
  static const String annualSubscriptionPlus = 'vertex_ai_annual_sub';
  static const String monthlySubscriptionPro = 'cortex_pro_monthly';
  static const String annualSubscriptionPro = 'cortex_pro_annual';
  static const String monthlySubscriptionUltra = 'cortex_ultra_monthly';
  static const String annualSubscriptionUltra = 'cortex_ultra_annual';

  static const Set<String> _subscriptionIds = {
    monthlySubscriptionPlus,
    annualSubscriptionPlus,
    monthlySubscriptionPro,
    annualSubscriptionPro,
    monthlySubscriptionUltra,
    annualSubscriptionUltra
  };

  final _purchaseCompletedController = StreamController<String>.broadcast();

  Stream<String> get onPurchaseCompleted => _purchaseCompletedController.stream;

  /// Fired when a simulated (test) purchase completes, so the funds screen can
  /// run the same confetti/optimistic-UI path as a real store purchase.
  final _testGrantCompletedController = StreamController<String>.broadcast();

  Stream<String> get onTestGrantCompleted => _testGrantCompletedController.stream;

  /// Duration of simulated test subscriptions granted by the debug-only test
  /// purchase flow. Mirrors DEFAULT_TEST_GRANT_MINUTES on the server.
  static const int testGrantDurationMinutes = 60;

  IntrovertNotificationService? _notificationService;
  AppLocalizations? _localizations;

  static final List<ProductDetails> _mockProducts = [
    ProductDetails(
        id: 'vertex_ai_monthly_sub',
        title: 'Plus Monthly',
        description: 'Test',
        price: '\$9.99',
        rawPrice: 9.99,
        currencyCode: 'USD'),
    ProductDetails(
        id: 'vertex_ai_annual_sub',
        title: 'Plus Annual',
        description: 'Test',
        price: '\$99.99',
        rawPrice: 99.99,
        currencyCode: 'USD'),
    ProductDetails(
        id: 'cortex_pro_monthly',
        title: 'Pro Monthly',
        description: 'Test',
        price: '\$19.99',
        rawPrice: 19.99,
        currencyCode: 'USD'),
    ProductDetails(
        id: 'cortex_pro_annual',
        title: 'Pro Annual',
        description: 'Test',
        price: '\$199.99',
        rawPrice: 199.99,
        currencyCode: 'USD'),
    ProductDetails(
        id: 'cortex_ultra_monthly',
        title: 'Ultra Monthly',
        description: 'Test',
        price: '\$99.99',
        rawPrice: 99.99,
        currencyCode: 'USD'),
    ProductDetails(
        id: 'cortex_ultra_annual',
        title: 'Ultra Annual',
        description: 'Test',
        price: '\$999.99',
        rawPrice: 999.99,
        currencyCode: 'USD'),
  ];

  static const String appPackageName = "com.vertex.cortex";

  static VoidCallback? onPreloadComplete;

  FundsBackend({this._userProvider}) {
    // Pre-populate state from cache so synchronous UI renders correctly before fetch
    loadFromCache();
    // Re-load if a background preload finishes after the instance is created
    onPreloadComplete = () {
      log('Background preload completed, reloading state from cache.',
          name: _logName);
      loadFromCache();
    };
  }

  void _notify() => notifyListeners();

  /// Preloads premium screen data (products + special offer) in the background.
  /// This should be called from AppInitializer after the app becomes ready.
  /// Returns true if data was successfully preloaded.
  static Future<bool> preloadInBackground() async {
    final logName = '$_logName.preload';

    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) {
      log('Cannot preload: User not authenticated.', name: logName);
      return false;
    }

    Future<bool> hasActiveSubscription() async {
      if (user.isAnonymous) return false;

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = snapshot.data();
      if (data == null || data['accountType'] == 'anonymous') return false;

      return SubscriptionEntitlement.fromUserData(data).isPaid;
    }

    final suppressOfferPreload =
        user.isAnonymous || await hasActiveSubscription();
    if (suppressOfferPreload) {
      CacheService.invalidate(CacheKey.premiumScreenState);
      log('Skipping premium offer preload for anonymous/subscribed user.',
          name: logName);
      return false;
    }

    // Check if we already have cached state
    final cachedState =
        CacheService.get<Map<String, dynamic>>(CacheKey.premiumScreenState);
    if (cachedState != null) {
      log('Premium screen state already cached, skipping preload.',
          name: logName);
      return true;
    }

    if (!await InternetService().hasInternet()) {
      log('Cannot preload: No internet connection.', name: logName);
      return false;
    }

    try {
      log('Starting background preload of premium screen data...',
          name: logName);

      // 1. Preload products (Don't abort if it fails, we still want the offer
      //    state). Store billing has no web implementation, so skip it there.
      bool productsLoaded = false;

      if (!kIsWeb && await InAppPurchase.instance.isAvailable()) {
        final response = await InAppPurchase.instance
            .queryProductDetails(_subscriptionIds);
        if (response.error == null && response.productDetails.isNotEmpty) {
          CacheService.set(CacheKey.premiumProducts, response.productDetails);
          log('Products cached: ${response.productDetails.length} items',
              name: logName);
          productsLoaded = true;
        } else {
          log('Failed to fetch products: ${response.error?.message ?? "empty"}',
              name: logName);
        }
      } else if (kIsWeb) {
        log('In-app purchases not available on web.', name: logName);
      } else {
        log('In-app purchases not available.', name: logName);
      }

      // 2. Preload special offer state without starting the 48h timer.
      final functions = FirebaseFunctions.instanceFor(region: 'europe-west1');
      final callable = functions.httpsCallable('checkOrStartSpecialOffer');
      final result = await callable.call<Map<String, dynamic>>({
        'startIfEligible': false,
      });

      final data = result.data;
      final status = data['status'] as String?;
      final expiresAt = data['expiresAt'] as int?;

      // 3. Cache the complete premium screen state
      final stateToCache = <String, dynamic>{
        'productsLoaded': productsLoaded,
        'specialOfferActive': status == 'active' && expiresAt != null,
        'specialOfferEligible': status == 'eligible',
        'specialOfferExpiresAt': expiresAt,
        'cachedAt': DateTime.now().millisecondsSinceEpoch,
      };

      CacheService.set(CacheKey.premiumScreenState, stateToCache);
      log('Premium screen state preloaded successfully (Offer active: ${status == 'active'}).',
          name: logName);

      onPreloadComplete?.call();

      return true;
    } catch (e) {
      log('Background preload failed: $e', name: logName, error: e);
      return false;
    }
  }

  /// Checks if premium screen data is already preloaded and valid.
  /// Returns true only if BOTH products and screen state are cached and valid.
  static bool get isPreloaded {
    final logName = '$_logName.isPreloaded';

    // 1. Check if screen state exists
    final cachedState =
        CacheService.get<Map<String, dynamic>>(CacheKey.premiumScreenState);
    if (cachedState == null) {
      log('isPreloaded: FALSE - no cached state', name: logName);
      return false;
    }

    // 2. Check if products exist (must have both)
    final cachedProducts =
        CacheService.get<List<ProductDetails>>(CacheKey.premiumProducts);
    if (cachedProducts == null || cachedProducts.isEmpty) {
      // Products expired but state didn't - invalidate state too
      log('isPreloaded: FALSE - no cached products', name: logName);
      CacheService.invalidate(CacheKey.premiumScreenState);
      return false;
    }

    // 3. Check if special offer has expired (if it was active)
    final expiresAt = cachedState['specialOfferExpiresAt'] as int?;
    if (expiresAt != null && cachedState['specialOfferActive'] == true) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now > expiresAt) {
        // Offer expired, invalidate cache to get fresh state
        log('isPreloaded: FALSE - special offer expired', name: logName);
        CacheService.invalidate(CacheKey.premiumScreenState);
        return false;
      }
    }

    log('isPreloaded: TRUE - ${cachedProducts.length} products cached',
        name: logName);
    return true;
  }

  void setNotificationService(IntrovertNotificationService service) {
    _notificationService = service;
    if (!_initialized) {
      _startListeningToPurchases();
    }
  }

  Future<void> updateLocalizationAndRefresh({
    required AppLocalizations localizations,
  }) async {
    _localizations = localizations;

    if (_products.isEmpty || AppDataState().needsRefresh) {
      await _fetchProductDetails();
    }
  }

  Future<void>? _loadingProducts;

  Future<void> _fetchProductDetails() => _loadingProducts ??=
      _loadProductDetails().whenComplete(() => _loadingProducts = null);

  Future<bool>? _refreshingCatalog;

  /// Refresh only product metadata, never reattach purchase listeners,
  /// restart promotions, clear good prices or replay a purchase.
  Future<bool> refreshCatalog() => _refreshingCatalog ??=
      _reloadCatalog().whenComplete(() => _refreshingCatalog = null);

  Future<bool> _reloadCatalog() async {
    if (isPurchasePending || isRestoringPurchases || isLoading ||
        _loadingProducts != null) return false;
    try {
      if (!kReleaseMode) {
        _products = _mockProducts;
      } else {
        if (kIsWeb) return false;
        final response = await _inAppPurchase.queryProductDetails(_subscriptionIds)
            .timeout(const Duration(seconds: 10));
        if (response.error != null || response.productDetails.isEmpty ||
            isPurchasePending || isRestoringPurchases) return false;
        final ids = response.productDetails.map((item) => item.id).toSet();
        if (!_products.every((item) => ids.contains(item.id))) return false;
        _products = response.productDetails;
      }
      CacheService.set(CacheKey.premiumProducts, _products);
      _errorMessage = null;
      _notify();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _startListeningToPurchases() {
    _purchaseStreamSubscription?.cancel();

    // in_app_purchase ships no web implementation: its platform instance is
    // never registered in the browser and touching the purchase stream throws
    // LateInitializationError synchronously — which, when this runs during a
    // provider build, becomes a full red error screen. Web entitlements come
    // from Fulcrum instead; only the auth listener is wired there.
    if (!kIsWeb) {
      _purchaseStreamSubscription = _inAppPurchase.purchaseStream
          .listen(_onPurchaseUpdated, onError: _onPurchaseStreamError);
    }

    _authSubscription?.cancel();
    _authSubscription = _auth.authStateChanges().listen((user) {
      _attachUserProvider();
    });

    _attachUserProvider();
  }

  Future<void> initialize({
    required IntrovertNotificationService notificationService,
    required AppLocalizations localizations,
  }) async {
    if (_initialized) return;
    _initialized = true;

    _notificationService = notificationService;
    _localizations = localizations;

    _startListeningToPurchases();

    await _fetchProductDetails();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    _notify();
  }

  void _setPurchasePending(bool value) {
    _isPurchasePending = value;
    _notify();
  }

  void _setRestoringPurchases(bool value) {
    _isRestoringPurchases = value;
    _notify();
  }

  void _setError(String message) {
    _errorMessage = message;
    _isLoading = false;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _restoreAttempt++;
    _restoreResultTimer?.cancel();
    _purchaseStreamSubscription?.cancel();
    _userProvider?.removeListener(_onUserDataChanged);
    _authSubscription?.cancel();
    _purchaseCompletedController.close();
    _testGrantCompletedController.close();
    super.dispose();
  }
}
