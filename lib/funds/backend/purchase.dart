part of 'service.dart';

extension FundsPurchase on FundsBackend {
  Future<void> purchase(ProductDetails product) async {
    if (isPurchasePending) {
      log('Purchase attempt ignored: Another purchase is already pending.',
          name: FundsBackend._logName);
      return;
    }

    // Web: in-app purchase has no web implementation — the product list is
    // empty there, but a stale cache or a racing tap must not reach the
    // plugin (its platform instance is never initialized on web and throws).
    if (kIsWeb) {
      log('Purchase blocked: store billing is unavailable on web.',
          name: FundsBackend._logName);
      _notificationService?.showNotification(
        message: _localizations?.anErrorOccurred ?? 'anErrorOccurred',
        type: NotificationType.error,
        oneLine: false,
      );
      _setPurchasePending(false);
      return;
    }

    _setPurchasePending(true);

    final user = _auth.currentUser;
    if (user == null) {
      log('Purchase blocked: User is not authenticated.',
          name: FundsBackend._logName);
      _setPurchasePending(false);
      return;
    }

    ProductDetails freshProductDetails;
    try {
      if (!await _inAppPurchase.isAvailable()) {
        throw Exception(
            "Billing service is not available at the moment of purchase.");
      }

      final response = await _inAppPurchase.queryProductDetails({product.id});
      if (response.error != null) {
        throw Exception(
            'Store error while refreshing product: ${response.error!.message}');
      }
      if (response.productDetails.isEmpty) {
        throw Exception(
            'Product with ID ${product.id} not found on the store. It might have been removed.');
      }

      freshProductDetails = response.productDetails.first;
      log('Successfully refreshed product details for ${product.id}',
          name: FundsBackend._logName);
    } catch (e) {
      log('Could not refresh product details before purchase: $e',
          name: FundsBackend._logName, error: e);
      _notificationService?.showNotification(
        message: _localizations?.productNotFound ?? 'productNotFound',
        type: NotificationType.error,
        oneLine: false,
      );
      _setPurchasePending(false);
      return;
    }

    await _crashlytics.setUserIdentifier(user.uid);
    await _crashlytics.setCustomKey('iap_product_id', freshProductDetails.id);

    PurchaseParam purchaseParam;

    if (defaultTargetPlatform == TargetPlatform.android) {
      if (freshProductDetails is! GooglePlayProductDetails) {
        log('Product details are not GooglePlayProductDetails.',
            name: FundsBackend._logName);
        _notificationService?.showNotification(
          message: _localizations?.anErrorOccurred ?? 'anErrorOccurred',
          type: NotificationType.error,
          oneLine: false,
        );
        _setPurchasePending(false);
        return;
      }
      final googlePlayProductDetails = freshProductDetails;
      final offerToken = googlePlayProductDetails.offerToken;

      final bool isSubscription =
          FundsBackend._subscriptionIds.contains(googlePlayProductDetails.id);

      if (isSubscription) {
        if (offerToken == null || offerToken.isEmpty) {
          log('Subscription ${googlePlayProductDetails.id} is missing a valid offerToken.',
              name: FundsBackend._logName);
          _notificationService?.showNotification(
              message:
                  _localizations?.cacheIsNotUpToDate ?? 'cacheIsNotUpToDate',
              type: NotificationType.error,
              oneLine: false);
          _setPurchasePending(false);
          return;
        }

        ChangeSubscriptionParam? changeParam;

        // Always consult the store, even before the user document has loaded.
        // Do not start a second subscription while ownership is uncertain.
        try {
          final android = _inAppPurchase
              .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
          final owned = await android.queryPastPurchases();
          if (owned.error != null) {
            throw StateError('Store ownership query failed');
          }
          final subscriptions = owned.pastPurchases
              .where((p) => FundsBackend._subscriptionIds.contains(p.productID))
              .toList();
          if (subscriptions.length > 1 ||
              subscriptions.any((p) => p.status != PurchaseStatus.purchased)) {
            throw StateError('Subscription ownership needs reconciliation');
          }
          if (subscriptions.isEmpty) {
            if (activeSubscriptionProductId?.isNotEmpty == true) {
              throw StateError('Store and account subscription disagree');
            }
          } else {
            final oldPurchase = subscriptions.single;
            if (oldPurchase.productID == googlePlayProductDetails.id) {
              throw StateError('Subscription already owned');
            }
            changeParam = ChangeSubscriptionParam(
              oldPurchaseDetails: oldPurchase,
              replacementMode: ReplacementMode.withTimeProration,
            );
          }
        } catch (e) {
          log('Subscription purchase requires restore: $e',
              name: FundsBackend._logName);
          _notificationService?.showNotification(
            message: 'Please tap "Restore Purchases" first to sync your account.',
            type: NotificationType.error,
            oneLine: false,
          );
          _setPurchasePending(false);
          return;
        }

        purchaseParam = GooglePlayPurchaseParam(
          productDetails: googlePlayProductDetails,
          applicationUserName: user.uid,
          offerToken: offerToken,
          changeSubscriptionParam: changeParam,
        );
      } else {
        purchaseParam = PurchaseParam(
          productDetails: freshProductDetails,
          applicationUserName: user.uid,
        );
      }
    } else {
      purchaseParam = PurchaseParam(
        productDetails: freshProductDetails,
        applicationUserName: user.uid,
      );
    }

    try {
      if (_auth.currentUser?.uid != user.uid) {
        _setPurchasePending(false);
        return;
      }
      final bool started;
      if (FundsBackend._subscriptionIds.contains(product.id)) {
        started = await _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);
      } else {
        started = await _inAppPurchase.buyConsumable(
          purchaseParam: purchaseParam,
          autoConsume: defaultTargetPlatform != TargetPlatform.android,
        );
      }
      if (!started) _setPurchasePending(false);
    } catch (e, stack) {
      log('Error initiating purchase flow: $e',
          name: FundsBackend._logName, error: e);

      final errorString = e.toString().toLowerCase();
      if (errorString.contains('user canceled') ||
          errorString.contains('canceled') ||
          errorString.contains('storekiterror')) {
      } else {
        _notificationService?.showNotification(
            message: _localizations?.anErrorOccurred ?? 'anErrorOccurred',
            type: NotificationType.error);
        await _crashlytics.recordError(e, stack,
            reason: 'Error on buy call', fatal: false);
      }
      _setPurchasePending(false);
    }
  }

  Future<void> manageSubscription() async {
    final user = _auth.currentUser;
    if (user == null) return;

    Uri url;
    if (Platform.isIOS) {
      url = Uri.parse('https://apps.apple.com/account/subscriptions');
    } else {
      url = Uri.parse(
          'https://play.google.com/store/account/subscriptions?package=${FundsBackend.appPackageName}');
    }

    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      log('Could not launch subscription management URL.',
          name: FundsBackend._logName);
    }
  }

  Future<void> restorePurchases() async {
    if (isPurchasePending) return;

    // Web: no store billing implementation exists (see purchase()).
    if (kIsWeb) {
      log('Restore blocked: store billing is unavailable on web.',
          name: FundsBackend._logName);
      return;
    }

    _setPurchasePending(true);
    _setRestoringPurchases(true);
    final attempt = ++_restoreAttempt;
    _restoreAttemptSawPurchase = false;
    _restoreResultTimer?.cancel();

    try {
      log('Restoring purchases...', name: FundsBackend._logName);
      if (!await _inAppPurchase.isAvailable()) {
        throw StateError('Store billing is unavailable');
      }
      await _inAppPurchase.restorePurchases();
      if (_disposed || attempt != _restoreAttempt || _restoreAttemptSawPurchase) {
        return;
      }
      _restoreResultTimer = Timer(const Duration(seconds: 12), () {
        if (_disposed || attempt != _restoreAttempt) return;
        _restoreResultTimer = null;
        _setRestoringPurchases(false);
        _setPurchasePending(false);
        log('Restore completed with no store transactions.',
            name: FundsBackend._logName);
        _notificationService?.showNotification(
          message: _localizations?.restorePurchasesNoResults ??
              'restorePurchasesNoResults',
          type: NotificationType.neutral,
          oneLine: false,
        );
      });
    } catch (e) {
      log('Restore failed: $e', name: FundsBackend._logName, error: e);
      _restoreResultTimer?.cancel();
      _restoreResultTimer = null;
      _restoreAttempt++;
      _setRestoringPurchases(false);
      _notificationService?.showNotification(
        message: _localizations?.anErrorOccurred ?? 'anErrorOccurred',
        type: NotificationType.error,
      );
      _setPurchasePending(false);
    }
  }

  void _onPurchaseUpdated(List<PurchaseDetails> purchaseDetailsList) {
    if (_isRestoringPurchases &&
        purchaseDetailsList.any(
          (purchase) => purchase.status != PurchaseStatus.pending,
        )) {
      final hasRestoredTransaction = purchaseDetailsList.any((purchase) =>
          purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored);
      _restoreAttemptSawPurchase = true;
      _restoreResultTimer?.cancel();
      _restoreResultTimer = null;
      if (!hasRestoredTransaction) _setRestoringPurchases(false);
    }

    for (final purchaseDetails in purchaseDetailsList) {
      switch (purchaseDetails.status) {
        case PurchaseStatus.pending:
          _setPurchasePending(true);
          break;
        case PurchaseStatus.error:
          _handleFailedPurchase(purchaseDetails);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _verifyAndCompletePurchase(purchaseDetails);
          break;
        case PurchaseStatus.canceled:
          _handleCanceledPurchase(purchaseDetails);
          break;
      }
    }
  }

  void _handleFailedPurchase(PurchaseDetails purchaseDetails) {
    final errorCode = purchaseDetails.error?.code ?? '';
    final errorMessage = purchaseDetails.error?.message ??
        _localizations?.purchaseStreamError ??
        'purchaseStreamError';
    final errorString = purchaseDetails.error?.toString().toLowerCase() ?? '';

    final isUserCancelled =
        errorCode == 'canceled' || errorString.contains('user canceled');
    final isInsufficientFunds = errorCode == 'purchase_error' &&
        (errorMessage.contains('insufficient funds') ||
            errorMessage.contains('Payment declined') ||
            errorString.contains('billingunavailable'));
    final isAlreadyOwned = errorCode == 'item_already_owned';

    if (!isUserCancelled && !isInsufficientFunds && !isAlreadyOwned) {
      log('Purchase error: $errorMessage',
          name: FundsBackend._logName, error: purchaseDetails.error);
    }

    _notificationService?.showNotification(
      message: isUserCancelled ? "Cancelled" : errorMessage,
      type: isUserCancelled ? NotificationType.neutral : NotificationType.error,
      oneLine: false,
    );

    // Never finalize an error update as delivered. Only purchased/restored
    // transactions are eligible for server verification and completion.
    _setPurchasePending(false);
  }

  void _onPurchaseStreamError(dynamic error, StackTrace? stack) {
    log('Purchase Stream Error: $error',
        name: FundsBackend._logName, error: error);
    _notificationService?.showNotification(
      message: _localizations?.purchaseStreamError ?? 'purchaseStreamError',
      type: NotificationType.error,
      oneLine: false,
    );
    _setPurchasePending(false);
  }

  void _handleCanceledPurchase(PurchaseDetails d) {
    // A canceled store flow is not a delivered purchase. In particular, do
    // not call completePurchase here even if a platform wrapper reports a
    // pending completion flag.
    _setPurchasePending(false);
  }
}
