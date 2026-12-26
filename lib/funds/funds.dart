import 'package:cortex/brand/refresh.dart';
import 'plan_copy.dart';
import '../glass.dart';
import '../settings/widgets/panel.dart' show PanelButton;
import 'package:cortex/overflow.dart';
import 'package:cortex/loading.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// funds.dart

import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'package:confetti/confetti.dart';
import 'package:cortex/analytics/service.dart';
import 'package:cortex/app.dart';
import 'package:cortex/funds/skeleton.dart';
import 'package:cortex/funds/widgets/subscriptions.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';

// Local Imports
import '../../webview.dart';
import '../appbar.dart';
import '../login/upgrade.dart';
import '../navigation.dart';
import '../notifications/introvert.dart';
import '../server/user.dart';
import '../server/subscription.dart';
import '../theme.dart';
import 'backend.dart';

part 'funds/sandbox.dart';
part 'funds/purchases.dart';
part 'funds/layout.dart';
part 'funds/badges.dart';

class FundsScreen extends StatelessWidget implements PanelSizing {
  @override
  double get panelHeight => .81;

  /// Optionally pre-select a plan tier when opening the screen.
  /// 'plus' | 'pro' | 'ultra'. Defaults to 'plus'.
  final String? initialPlanType;
  final String? initialBilling;

  const FundsScreen({super.key, this.initialPlanType, this.initialBilling});

  @override
  Widget build(BuildContext context) {
    return FundsScreenView(initialPlanType: initialPlanType, initialBilling: initialBilling);
  }
}

class FundsScreenView extends StatefulWidget {
  final String? initialPlanType;
  final String? initialBilling;

  const FundsScreenView({super.key, this.initialPlanType, this.initialBilling});

  @override
  State<FundsScreenView> createState() => _FundsScreenViewState();
}

class _FundsScreenViewState extends State<FundsScreenView> {
  bool _refreshing = false;
  bool get _sheet => ModalRoute.of(context) is ModalBottomSheetRoute;

  Future<void> _refresh() async {
    if (_refreshing || _backend.isLoading || _backend.isPurchasePending ||
        _backend.isRestoringPurchases) return;
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() => _refreshing = true);
    final result = _backend.refreshCatalog();
    await Future.wait<void>([
      PlanCopy.refresh(),
      if (!reduced) Future<void>.delayed(const Duration(milliseconds: 690)),
    ]);
    final ok = await result;
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (!ok) {
      _showCustomNotification(message: AppLocalizations.of(context)!.anErrorOccurred,
          isSuccess: NotificationType.error);
    }
  }

  // --- UI State ---
  final List<String> _planTypes = ['plus', 'pro', 'ultra'];
  late final PageController _pageController;

  // Initial page 1 maps to "Pro" (0=Plus, 1=Pro, 2=Ultra)
  int _currentPage = 0;

  late final Map<String, String> _selectedBillingOptions = {
    'plus': 'monthly',
    'pro': 'monthly',
    'ultra': 'monthly',
  };

  late final List<ScrollController> _scrollControllers;

  bool _isContentLoaded = false;

  // Start with no offset - content visible immediately when data is ready
  Offset _contentOffset = Offset.zero;

  bool _hasAnyBenefitListAnimated = false;
  late final ConfettiController _confettiController;
  StreamSubscription? _purchaseCompletedSubscription;
  StreamSubscription? _testGrantCompletedSubscription;

  SubscriptionEntitlement _uiSubscription = SubscriptionEntitlement.none;

  /// Plan index of the currently active tier (0 free, 1 plus, 2 pro, 3 ultra).
  int get _uiActiveSubscriptionLevel =>
      _uiSubscription.effectiveTier.planIndex;

  /// Billing cadence of the active plan; the 'monthly' fallback mirrors the
  /// old inference for paid grants without a stored billing period.
  String? get _uiActiveSubscriptionOption => _uiSubscription.isPaid
      ? (_uiSubscription.billingPeriod?.value ?? 'monthly')
      : null;

  /// Whether the active entitlement is a lifetime grant.
  bool get _uiIsLifetime =>
      _uiSubscription.isActive &&
      _uiSubscription.mode == SubscriptionMode.lifetime;

  late FundsBackend _backend;
  bool _isEmulator = false;

  // --- Special Offer Countdown State ---
  Timer? _countdownTimer;
  final ValueNotifier<String> _countdownNotifier = ValueNotifier<String>('');
  bool _isSpecialOfferChecked = false;

  Future<void> _checkIfEmulator() async {
    final deviceInfo = DeviceInfoPlugin();
    bool isEm = false;
    try {
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        isEm = !androidInfo.isPhysicalDevice;
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        isEm = !iosInfo.isPhysicalDevice;
      }
    } catch (e) {
      log("Error checking device: $e");
    }
    if (mounted) setState(() => _isEmulator = isEm);
  }

  @override
  void initState() {
    super.initState();

    // If opened with an explicit plan, jump there; default is Plus (index 0).
    final initialType = widget.initialPlanType;
    if (initialType != null) {
      final idx = _planTypes.indexOf(initialType);
      if (idx >= 0) _currentPage = idx;
    }

    if (widget.initialBilling == 'annual') {
      _selectedBillingOptions[_planTypes[_currentPage]] = 'annual';
    }
    PlanCopy.readActivated();
    // Access the provider synchronously — safe in initState with listen: false.
    _backend = Provider.of<FundsBackend>(context, listen: false);

    // If the backend already has products in memory or the cache is warm,
    // skip the skeleton immediately. This prevents shimmer flicker when
    // revisiting the screen after the first load.
    final hasData = _backend.allProducts.isNotEmpty ||
        !_backend.isLoading ||
        FundsBackend.isPreloaded;
    if (hasData) {
      _isSpecialOfferChecked = true;
      _isContentLoaded = true;
      log('[FundsScreen] Data ready (warm), skipping skeleton');
    } else {
      _isSpecialOfferChecked = false;
      _isContentLoaded = false;
      log('[FundsScreen] Data cold, will show skeleton');
    }

    _checkIfEmulator();
    _pageController = PageController(initialPage: _currentPage);
    _scrollControllers =
        List.generate(_planTypes.length, (_) => ScrollController());
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 1));

    // Log screen view
    AnalyticsService().logFundsScreen();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _backend = Provider.of<FundsBackend>(context, listen: false);

      final localizations = AppLocalizations.of(context)!;
      await _backend.updateLocalizationAndRefresh(localizations: localizations);
      if (!mounted) return;

      _backend.addListener(_onBackendUpdate);
      _initializeUiStateFromBackend();

      _purchaseCompletedSubscription =
          _backend.onPurchaseCompleted.listen((String purchasedProductId) {
        if (mounted) {
          _confettiController.play();
          _updateUiAfterPurchase(purchasedProductId);
          // Log successful purchase
          AnalyticsService().logPurchaseSuccess(
            productId: purchasedProductId,
            productType: 'subscription',
            value: 0.0, // Backend doesn't expose price here
            currency: 'USD',
          );
        }
      });

      // Simulated (test) purchases complete through the same UX path so the
      // whole lifecycle is exercised identically to a real store purchase.
      _testGrantCompletedSubscription =
          _backend.onTestGrantCompleted.listen((String productId) {
        if (mounted) {
          _confettiController.play();
          _updateUiAfterTestGrant(productId);
          AnalyticsService().logPurchaseSuccess(
            productId: productId,
            productType: 'subscription',
            value: 0.0, // Simulated purchase — no real charge.
            currency: 'USD',
          );
        }
      });

      // Check if data is already preloaded (from background)
      // This covers: cache exists OR backend already has products loaded
      if (FundsBackend.isPreloaded || _backend.allProducts.isNotEmpty) {
        log('[FundsScreen] Data ready - loading from cache/backend');
        // Load from cache if backend is empty but cache exists
        if (_backend.allProducts.isEmpty && FundsBackend.isPreloaded) {
          log('[FundsScreen] Loading from cache...');
          _backend.loadFromCache();
        }
        setState(() {
          _isSpecialOfferChecked = true;
          _isContentLoaded = true;
          _contentOffset = Offset.zero;
        });
        if (_backend.isSpecialOfferEligible && !_backend.isSpecialOfferActive) {
          _backend.checkOrStartSpecialOffer().whenComplete(() {
            if (mounted) {
              _startCountdownTimer();
            }
          });
        } else {
          _startCountdownTimer();
        }
      } else {
        // PERF: Background preload may have just started (parallel with heavy libs).
        // Poll briefly (max 2.5s, 250ms intervals) before falling back to server fetch.
        // This avoids showing the skeleton when data arrives shortly after.
        log('[FundsScreen] Waiting briefly for background preload to complete...');
        _waitForPreloadOrFetch(localizations);
      }
    });
  }

  /// Polls for background preload completion with a short timeout.
  /// If data arrives within [maxWaitMs], shows it instantly (no skeleton).
  /// Falls back to a direct server fetch if the timeout expires.
  void _waitForPreloadOrFetch(
    AppLocalizations localizations, {
    int elapsedMs = 0,
    int intervalMs = 200,
    int maxWaitMs = 2000,
  }) {
    if (!mounted) return;

    if (FundsBackend.isPreloaded || _backend.allProducts.isNotEmpty) {
      // Preload finished while we were waiting — use cached data immediately
      log('[FundsScreen] Preload arrived after ${elapsedMs}ms, skipping skeleton');
      if (_backend.allProducts.isEmpty && FundsBackend.isPreloaded) {
        _backend.loadFromCache();
      }
      if (mounted) {
        setState(() {
          _isSpecialOfferChecked = true;
          _isContentLoaded = true;
          _contentOffset = Offset.zero;
        });
      }
      if (_backend.isSpecialOfferEligible && !_backend.isSpecialOfferActive) {
        _backend.checkOrStartSpecialOffer().whenComplete(() {
          if (mounted) _startCountdownTimer();
        });
      } else {
        _startCountdownTimer();
      }
      return;
    }

    if (elapsedMs >= maxWaitMs) {
      // Timeout — fall back to standard server fetch (will show skeleton)
      log('[FundsScreen] Preload timeout after ${elapsedMs}ms, fetching from server...');
      _backend.checkOrStartSpecialOffer().whenComplete(() {
        if (mounted) {
          log('[FundsScreen] Server fetch complete');
          setState(() {
            _isSpecialOfferChecked = true;
          });
          _startCountdownTimer();
        }
      });
      return;
    }

    // Still waiting — check again after interval
    Future.delayed(Duration(milliseconds: intervalMs), () {
      _waitForPreloadOrFetch(
        localizations,
        elapsedMs: elapsedMs + intervalMs,
        intervalMs: intervalMs,
        maxWaitMs: maxWaitMs,
      );
    });
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _updateCountdown(); // Initial update
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateCountdown();
    });
  }

  void _updateCountdown() {
    if (!mounted) return;

    if (_uiActiveSubscriptionLevel > 0) {
      if (_countdownNotifier.value.isNotEmpty) {
        _countdownNotifier.value = '';
      }
      return;
    }

    final expiresAt = _backend.specialOfferExpiresAt;

    // If logic says offer is inactive (null expiry or inactive flag)
    if (expiresAt == null || !_backend.isSpecialOfferActive) {
      if (_countdownNotifier.value.isNotEmpty) {
        _countdownNotifier.value = '';
      }
      return;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final remaining = expiresAt - now;

    // --- CRITICAL CHANGE: Handle expiration cleanly ---
    if (remaining <= 0) {
      // Time is up!
      if (_countdownNotifier.value.isNotEmpty) {
        // Clear text immediately to trigger badge removal animation
        // and revert benefits colors.
        _countdownNotifier.value = '';
      }
      _countdownTimer?.cancel();
      return;
    }

    final duration = Duration(milliseconds: remaining);
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');

    _countdownNotifier.value = '$hours:$minutes:$seconds';
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownNotifier.dispose();
    _backend.removeListener(_onBackendUpdate);
    _pageController.dispose();
    for (var controller in _scrollControllers) {
      controller.dispose();
    }
    _purchaseCompletedSubscription?.cancel();
    _testGrantCompletedSubscription?.cancel();
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FundsBackend>(
      builder: (context, backend, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Scaffold(
              backgroundColor: _sheet ? Colors.transparent : AppColors.background,
              extendBodyBehindAppBar: !_sheet,
              appBar: _sheet ? null : CortexAppBar(
                leadingMode: CortexLeadingMode.back,
                titleText: 'Cortex',
                showGradient: false,
                scrollController: _scrollControllers[_currentPage],
                actionButton: Tooltip(
                  message: AppLocalizations.of(context)!.spaceRefresh,
                  child: AppBarButton(
                    onTap: _refresh,
                    child: CortexRefreshGlyph(busy: _refreshing),
                  ),
                ),
              ),
              body: Stack(
                children: [
                  if (!backend.hasError)
                    IgnorePointer(
                      ignoring: _refreshing,
                      child: AnimatedOpacity(
                        opacity: _refreshing ? .62 : 1,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero : const Duration(milliseconds: 220),
                        child: _buildMainContent(context, backend),
                      ),
                    ),
                  // AnimatedSwitcher fully removes the skeleton from the tree
                  // after fade-out, stopping the internal Shimmer animation and
                  // preventing render-object lifecycle conflicts.
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeOutCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: child,
                      );
                    },
                    child: _isContentLoaded
                        ? const SizedBox.shrink(
                            key: ValueKey('skeleton_gone'))
                        : const FundsSkeletonLoader(
                            key: ValueKey('skeleton')),
                  ),
                  if (backend.hasError)
                    _buildErrorScreen(context, backend.errorMessage!),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 25,
                gravity: 0.2,
                emissionFrequency: 0.03,
                maxBlastForce: 20,
                minBlastForce: 8,
                particleDrag: 0.05,
                colors: const [
                  Colors.green,
                  Colors.blue,
                  Colors.pink,
                  Colors.orange,
                  Colors.purple
                ],
              ),
            ),
          ],
        );
      },
    );
  }


  void _updateView(void Function() change) => setState(change);
}
