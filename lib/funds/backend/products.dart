part of 'service.dart';

class TrialInfo {
  final String days;
  final String truePrice;
  final double trueRawPrice;

  TrialInfo(this.days, this.truePrice, this.trueRawPrice);
}

TrialInfo? getTrialInfo(ProductDetails? product) {
  if (product == null) return null;
  try {
    if (defaultTargetPlatform == TargetPlatform.android &&
        product is GooglePlayProductDetails) {
      final offers = product.productDetails.subscriptionOfferDetails;
      if (offers != null && offers.isNotEmpty) {
        for (final offer in offers) {
          final phases = offer.pricingPhases;
          if (phases.length > 1) {
            final firstPhase = phases.first;
            final lastPhase = phases.last;
            if (firstPhase.priceAmountMicros == 0) {
              int days = 0;
              final period = firstPhase.billingPeriod;
              if (period.endsWith('D')) {
                days =
                    int.tryParse(period.substring(1, period.length - 1)) ?? 0;
              } else if (period.endsWith('W')) {
                days = (int.tryParse(period.substring(1, period.length - 1)) ??
                        0) *
                    7;
              } else if (period.endsWith('M')) {
                days = (int.tryParse(period.substring(1, period.length - 1)) ??
                        0) *
                    30;
              }
              if (days > 0) {
                return TrialInfo(days.toString(), lastPhase.formattedPrice,
                    lastPhase.priceAmountMicros / 1000000);
              }
            }
          }
        }
      }
    } else if (defaultTargetPlatform == TargetPlatform.iOS &&
        product is AppStoreProductDetails) {
      final introPrice = product.skProduct.introductoryPrice;
      if (introPrice != null &&
          introPrice.paymentMode == SKProductDiscountPaymentMode.freeTrail) {
        final period = introPrice.subscriptionPeriod;
        int days = 0;
        if (period.unit == SKSubscriptionPeriodUnit.day) {
          days = period.numberOfUnits;
        } else if (period.unit == SKSubscriptionPeriodUnit.week) {
          days = period.numberOfUnits * 7;
        } else if (period.unit == SKSubscriptionPeriodUnit.month) {
          days = period.numberOfUnits * 30;
        }
        if (days > 0) {
          return TrialInfo(days.toString(), product.price, product.rawPrice);
        }
      }
    }
  } catch (e) {
    debugPrint("Trial info parse error: $e");
  }
  return null;
}

extension FundsProducts on FundsBackend {
  Future<void> _loadProductDetails() async {
    if (AppDataState().needsRefresh) {
      CacheService.invalidate(CacheKey.premiumProducts);
    }

    final cachedProducts =
        CacheService.get<List<ProductDetails>>(CacheKey.premiumProducts);

    if (cachedProducts != null && cachedProducts.isNotEmpty) {
      log('Cache hit! Initializing with cached product data.',
          name: FundsBackend._logName);
      _products = cachedProducts;
      _errorMessage = null;
      _setLoading(false);
    } else {
      _setLoading(true);
    }

    if (!kReleaseMode) {
      log('Running in Test Mode. Using mock product data.',
          name: FundsBackend._logName);
      await Future.delayed(const Duration(milliseconds: 800));
      _products = FundsBackend._mockProducts;
      CacheService.set(CacheKey.premiumProducts, FundsBackend._mockProducts);
      _errorMessage = null;
      _setLoading(false);
      return;
    }

    if (kIsWeb) {
      // Store billing has no web implementation. Fulcrum-managed entitlements
      // keep working, but there are no store products to list.
      log('Products not fetched: store billing is unavailable on web.',
          name: FundsBackend._logName);
      _products = const [];
      _errorMessage = null;
      _setLoading(false);
      return;
    }

    String? failure;
    try {
      const limit = Duration(seconds: 10);
      if (!await InternetService().hasInternet().timeout(limit)) {
        failure = _localizations?.noInternetConnection ?? 'noInternetConnection';
        return;
      }
      if (_disposed) return;
      if (!await _inAppPurchase.isAvailable().timeout(limit)) {
        failure = _localizations?.anErrorOccurred ?? 'anErrorOccurred';
        return;
      }
      if (_disposed) return;

      final response = await queryStoreCatalog(
        () => _inAppPurchase.queryProductDetails(FundsBackend._subscriptionIds),
      );
      if (_disposed) return;
      final error = response.error;
      if (error != null) {
        log('Catalog unavailable: ${error.source}/${error.code}',
            name: FundsBackend._logName);
        failure = _localizations?.anErrorOccurred ?? 'anErrorOccurred';
        return;
      }
      if (response.productDetails.isEmpty) {
        failure = _localizations?.noProductsFound ?? 'noProductsFound';
        return;
      }

      _products = response.productDetails;
      CacheService.set(CacheKey.premiumProducts, _products);
    } catch (e, stack) {
      failure = _localizations?.anErrorOccurred ?? 'anErrorOccurred';
      try {
        await _crashlytics.recordError(
          e,
          stack,
          reason: 'Store catalog lookup failed',
          fatal: false,
        );
      } catch (reportError) {
        log('Catalog error reporting failed', error: reportError,
            name: FundsBackend._logName);
      }
    } finally {
      if (!_disposed) {
        // A failed background refresh must not hide usable cached prices.
        _errorMessage = _products.isEmpty ? failure : null;
        _setLoading(false);
      }
    }
  }
}
