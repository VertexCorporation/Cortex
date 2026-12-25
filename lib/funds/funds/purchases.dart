part of '../funds.dart';

extension _FundsScreenViewStatePurchases on _FundsScreenViewState {
  void _initializeUiStateFromBackend() {
    if (!mounted) return;
    final backend = Provider.of<FundsBackend>(context, listen: false);
    _updateView(() {
      _uiSubscription = backend.subscription;
      final userLevel = _uiActiveSubscriptionLevel;
      final activeOption = _uiActiveSubscriptionOption;

      if (userLevel > 0 &&
          activeOption != null &&
          userLevel - 1 < _planTypes.length) {
        final activePlanType = _planTypes[userLevel - 1];
        _selectedBillingOptions[activePlanType] = activeOption;
      }
    });
  }

  void _onBackendUpdate() {
    if (!mounted) return;
    final backend = Provider.of<FundsBackend>(context, listen: false);
    final newSubscription = backend.subscription;
    if (newSubscription != _uiSubscription) {
      _updateView(() {
        _uiSubscription = newSubscription;
        final userLevel = _uiActiveSubscriptionLevel;
        final activeOption = _uiActiveSubscriptionOption;
        if (userLevel > 0 &&
            activeOption != null &&
            userLevel - 1 < _planTypes.length) {
          final activePlanType = _planTypes[userLevel - 1];
          _selectedBillingOptions[activePlanType] = activeOption;
        }
      });
    }
  }

  void _updateUiAfterPurchase(String purchasedProductId) {
    String? planType;
    String? billingOption;
    int? planLevel;

    switch (purchasedProductId) {
      case FundsBackend.monthlySubscriptionPlus:
        planType = 'plus';
        billingOption = 'monthly';
        planLevel = 1;
        break;
      case FundsBackend.annualSubscriptionPlus:
        planType = 'plus';
        billingOption = 'annual';
        planLevel = 1;
        break;
      case FundsBackend.monthlySubscriptionPro:
        planType = 'pro';
        billingOption = 'monthly';
        planLevel = 2;
        break;
      case FundsBackend.annualSubscriptionPro:
        planType = 'pro';
        billingOption = 'annual';
        planLevel = 2;
        break;
      case FundsBackend.monthlySubscriptionUltra:
        planType = 'ultra';
        billingOption = 'monthly';
        planLevel = 3;
        break;
      case FundsBackend.annualSubscriptionUltra:
        planType = 'ultra';
        billingOption = 'annual';
        planLevel = 3;
        break;
    }

    if (planType != null && billingOption != null && planLevel != null) {
      _updateView(() {
        _selectedBillingOptions[planType!] = billingOption!;
        // Optimistic entitlement so the UI reflects the purchase immediately;
        // the backend's authoritative write replaces it on the next update.
        _uiSubscription = SubscriptionEntitlement(
          tier: SubscriptionTier.values[planLevel!],
          mode: SubscriptionMode.renewable,
          status: SubscriptionStatus.active,
          expiresAt: DateTime.now().add(const Duration(days: 370)),
          billingPeriod: billingOption == 'annual'
              ? SubscriptionBillingPeriod.annual
              : SubscriptionBillingPeriod.monthly,
        );
      });
    }
  }

  /// Optimistic entitlement after a simulated purchase: mirrors what the
  /// server wrote (short-lived promotional `internal_test` grant), so the
  /// UI is accurate even before the Firestore listener catches up.
  void _updateUiAfterTestGrant(String productId) {
    final SubscriptionTier tier;
    switch (productId) {
      case FundsBackend.monthlySubscriptionPlus:
      case FundsBackend.annualSubscriptionPlus:
        tier = SubscriptionTier.plus;
        break;
      case FundsBackend.monthlySubscriptionPro:
      case FundsBackend.annualSubscriptionPro:
        tier = SubscriptionTier.pro;
        break;
      case FundsBackend.monthlySubscriptionUltra:
      case FundsBackend.annualSubscriptionUltra:
        tier = SubscriptionTier.ultra;
        break;
      default:
        return;
    }

    _updateView(() {
      _uiSubscription = SubscriptionEntitlement(
        tier: tier,
        mode: SubscriptionMode.promotional,
        status: SubscriptionStatus.active,
        expiresAt: DateTime.now().add(
            const Duration(minutes: FundsBackend.testGrantDurationMinutes)),
        source: SubscriptionSource.internalTest,
        testGrant: true,
      );
    });
  }

  /// Maps a (plan, billing) selection to the store product ID.
  String? _resolveSubscriptionProductId(String planType, String billingOption) {
    final bool isAnnual = billingOption == 'annual';
    if (planType == 'plus') {
      return isAnnual
          ? FundsBackend.annualSubscriptionPlus
          : FundsBackend.monthlySubscriptionPlus;
    }
    if (planType == 'pro') {
      return isAnnual
          ? FundsBackend.annualSubscriptionPro
          : FundsBackend.monthlySubscriptionPro;
    }
    if (planType == 'ultra') {
      return isAnnual
          ? FundsBackend.annualSubscriptionUltra
          : FundsBackend.monthlySubscriptionUltra;
    }
    return null;
  }

  void _onPrimaryButtonPressed() {
    final backend = Provider.of<FundsBackend>(context, listen: false);
    final localizations = AppLocalizations.of(context)!;
    final isAnonymous = context.read<UserProvider>().isAnonymous;

    if (isAnonymous) {
      navigateToScreen(const UpgradeAccountScreen(),
          direction: const Offset(0.0, 1.0));
      FocusScope.of(context).unfocus();
      return;
    }
    if (backend.isPurchasePending) return;

    // Debug test accounts replace the store checkout with the simulated one
    // (server-verified via `isVertex`; see FundsTestGrants). Products may be
    // empty on emulators — the simulated flow does not need store details.
    if (backend.isTestPurchaseAvailable) {
      _onTestModePrimaryButtonPressed();
      return;
    }

    if (backend.allProducts.isEmpty) {
      _showCustomNotification(
          message: localizations.productNotFound,
          isSuccess: NotificationType.error);
      return;
    }

    final planType = _planTypes[_currentPage];
    final int planLevel = _currentPage + 1;
    final billingOption = _selectedBillingOptions[planType]!;
    final int activePlanLevel = _uiActiveSubscriptionLevel;

    if (activePlanLevel > planLevel ||
        (activePlanLevel == planLevel &&
            (_uiIsLifetime ||
                billingOption == _uiActiveSubscriptionOption))) {
      backend.manageSubscription();
      return;
    }

    final String? productIdToPurchase =
        _resolveSubscriptionProductId(planType, billingOption);

    if (productIdToPurchase != null) {
      try {
        final productDetails =
            backend.allProducts.firstWhere((p) => p.id == productIdToPurchase);
        // Log purchase initiated
        AnalyticsService().logPurchaseInitiated(
          productId: productIdToPurchase,
          productType: 'subscription',
        );
        backend.purchase(productDetails);
      } catch (e) {
        log('Attempted to purchase a product not found: $productIdToPurchase',
            name: 'FundsScreen', error: e);
        // Log purchase failure
        AnalyticsService().logPurchaseFailure(
          productId: productIdToPurchase,
          productType: 'subscription',
          error: 'product_not_found',
        );
        _showCustomNotification(
            message: localizations.productNotFound,
            isSuccess: NotificationType.error);
      }
    }
  }

  void _showTermsAndConditions() async {
    if (!mounted) return;
    final localizations = AppLocalizations.of(context)!;
    const String termsUrl = "https://vertexishere.com/cortex-terms-of-service";
    const String policyUrl = "https://vertexishere.com/cortex-privacy-policy";
    await showAppWebViewModal(context, localizations.termsOfService, termsUrl);
    if (!mounted) return;
    await showAppWebViewModal(context, localizations.privacyPolicy, policyUrl);
  }

  /// Primary button behavior while the simulated (test) flow is active:
  /// an active test entitlement is "managed" by revoking it — the store's
  /// management page is meaningless for test grants.
  void _onTestModePrimaryButtonPressed() {
    final backend = Provider.of<FundsBackend>(context, listen: false);

    if (_uiSubscription.isTestEntitlement && _uiSubscription.isActive) {
      CortexHaptics.lightImpact();
      backend.revokeTestSubscription();
      return;
    }

    final planType = _planTypes[_currentPage];
    final billingOption = _selectedBillingOptions[planType]!;
    _showTestPurchaseSheet(planType, billingOption);
  }

  /// Opens the simulated checkout sheet: plan/period/price plus an explicit
  /// "no real charge" disclosure. Confirming calls the Fulcrum test grant.
  Future<void> _showTestPurchaseSheet(
      String planType, String billingOption) async {
    final backend = Provider.of<FundsBackend>(context, listen: false);
    final productId = _resolveSubscriptionProductId(planType, billingOption);
    if (productId == null) return;

    // Price is displayed when store products are available (physical debug
    // devices); on emulators the sheet falls back to plan/period only.
    ProductDetails? product;
    for (final p in backend.allProducts) {
      if (p.id == productId) {
        product = p;
        break;
      }
    }

    await showCortexSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return TestPurchaseSheet(
          planType: planType,
          billingOption: billingOption,
          price: product?.price,
          onConfirmed: () => backend.purchaseTestSubscription(productId),
        );
      },
    );
  }

  void _showCustomNotification(
      {required String message, required NotificationType isSuccess}) {
    if (mounted) {
      Provider.of<IntrovertNotificationService>(context, listen: false)
          .showNotification(
              message: message,
              type: isSuccess,
              oneLine: false,
              fontSize: 0.025);
    }
  }
}
