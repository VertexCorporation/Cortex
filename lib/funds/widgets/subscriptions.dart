import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// subscriptions.dart (FINAL, REFINED & CLEANED - NO LOGOS)
// This version integrates the central ScrollFog widget internally and removes
// heavy PNG assets for a cleaner, faster UI.

import 'dart:async';

import 'package:cortex/app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cortex/l10n/app_localizations.dart';

import '../../fog.dart';
import '../../server/subscription.dart';
import '../../theme.dart';
import '../backend.dart';
import '../plan_copy.dart';
import '../../tasks/limits.dart';

part 'subscriptions/plans.dart';
part 'subscriptions/benefits.dart';

extension StringVariant on String {
  String capitalize() {
    if (isEmpty) return "";
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}

class SubscriptionContentWidget extends StatefulWidget {
  final String planType;
  final bool compact;
  final Widget? header;
  final List<ProductDetails> availableProducts;
  final String selectedBillingOption;
  final SubscriptionEntitlement subscription;
  final ValueChanged<String> onBillingOptionChanged;
  final ScrollController? scrollController;
  final bool animateBenefits;
  final VoidCallback onBenefitsAnimated;
  final bool isSpecialOfferActive;

  const SubscriptionContentWidget({
    super.key,
    required this.planType,
    this.compact = false,
    this.header,
    required this.availableProducts,
    required this.selectedBillingOption,
    required this.subscription,
    required this.onBillingOptionChanged,
    this.scrollController,
    required this.animateBenefits,
    required this.onBenefitsAnimated,
    this.isSpecialOfferActive = false,
  });

  @override
  State<SubscriptionContentWidget> createState() =>
      _SubscriptionContentWidgetState();
}

class _SubscriptionContentWidgetState extends State<SubscriptionContentWidget>
    with SingleTickerProviderStateMixin {
  final _fallbackScroll = ScrollController();
  late AnimationController _shineController;
  late Animation<double> _shineAnimation;
  ScrollPhysics _scrollPhysics = const ClampingScrollPhysics();

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _shineAnimation = Tween<double>(
      begin: -1.5,
      end: 1.5,
    ).animate(CurvedAnimation(parent: _shineController, curve: Curves.linear));

    _shineController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) _shineController.forward(from: 0.0);
        });
      }
    });

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _shineController.forward();
    });
  }

  @override
  void dispose() {
    _fallbackScroll.dispose();
    _shineController.dispose();
    super.dispose();
  }

  String _getPriceForId(String id) {
    try {
      return widget.availableProducts.firstWhere((p) => p.id == id).price;
    } catch (e) {
      return '';
    }
  }

  /// Billing cadence of the active plan ('' when the user is free); the
  /// 'monthly' fallback keeps the Funds screen coherent for paid grants
  /// without a stored billing period.
  String get _activeBillingOption => widget.subscription.isPaid
      ? (widget.subscription.billingPeriod?.value ?? 'monthly')
      : '';

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width.clamp(0.0, 500.0);
    final screenHeight = screenSize.height;

    final double horizontalPadding = screenWidth * 0.06;
    final double verticalSpacingSmall = screenHeight * 0.005;
    final double verticalSpacingMedium = screenHeight * 0.01;
    final double verticalSpacingLarge = screenHeight * 0.03;

    String purchaseKey, descriptionKey, monthlyId, annualId;
    int currentPlanLevel;

    switch (widget.planType) {
      case 'pro':
        purchaseKey = localizations.purchasePro;
        descriptionKey = localizations.proDescription;
        monthlyId = FundsBackend.monthlySubscriptionPro;
        annualId = FundsBackend.annualSubscriptionPro;
        currentPlanLevel = 2;
        break;
      case 'ultra':
        purchaseKey = localizations.purchaseUltra;
        descriptionKey = localizations.ultraDescription;
        monthlyId = FundsBackend.monthlySubscriptionUltra;
        annualId = FundsBackend.annualSubscriptionUltra;
        currentPlanLevel = 3;
        break;
      default: // 'plus'
        purchaseKey = localizations.purchasePlus;
        descriptionKey = localizations.plusDescription;
        monthlyId = FundsBackend.monthlySubscriptionPlus;
        annualId = FundsBackend.annualSubscriptionPlus;
        currentPlanLevel = 1;
    }

    ProductDetails? annualProductDetails;
    try {
      annualProductDetails = widget.availableProducts.firstWhere(
        (p) => p.id == annualId,
      );
    } catch (e) {
      annualProductDetails = null;
    }

    ProductDetails? monthlyProductDetails;
    try {
      monthlyProductDetails = widget.availableProducts.firstWhere(
        (p) => p.id == monthlyId,
      );
    } catch (e) {
      monthlyProductDetails = null;
    }

    final annualTrialInfo = getTrialInfo(annualProductDetails);

    // --- Monthly equivalent ---
    final String formattedMonthlyEquivalentPrice;
    if (annualTrialInfo != null && annualTrialInfo.trueRawPrice > 0) {
      final currencySymbol = annualTrialInfo.truePrice.replaceAll(
        RegExp(r'[\d.,\s]'),
        '',
      );
      final monthlyPrice = (annualTrialInfo.trueRawPrice / 12).toStringAsFixed(
        2,
      );
      formattedMonthlyEquivalentPrice = "$currencySymbol$monthlyPrice";
    } else if (annualProductDetails != null &&
        annualProductDetails.rawPrice > 0) {
      final currencySymbol = annualProductDetails.price.replaceAll(
        RegExp(r'[\d.,\s]'),
        '',
      );
      final monthlyPrice = (annualProductDetails.rawPrice / 12).toStringAsFixed(
        2,
      );
      formattedMonthlyEquivalentPrice = "$currencySymbol$monthlyPrice";
    } else {
      formattedMonthlyEquivalentPrice = '...';
    }

    final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final String annualTotalPrice = annualTrialInfo != null
        ? annualTrialInfo.truePrice
        : (annualProductDetails?.price ?? _getPriceForId(annualId));
    final String annualPrimaryDesc = annualTrialInfo != null
        ? localizations.trialAnnualDescription(
            annualTrialInfo.days,
            annualTrialInfo.truePrice,
          )
        : localizations.annualTotalDescription(annualTotalPrice);

    final monthlyTrialInfo = getTrialInfo(monthlyProductDetails);
    final String monthlyTotalPrice = monthlyTrialInfo != null
        ? monthlyTrialInfo.truePrice
        : (monthlyProductDetails?.price ?? _getPriceForId(monthlyId));
    final String monthlyPrimaryDesc = monthlyTrialInfo != null
        ? localizations.trialMonthlyDescription(
            monthlyTrialInfo.days,
            monthlyTrialInfo.truePrice,
          )
        : localizations.monthlyPlanDescription(monthlyTotalPrice);

    final String? annualSecondaryDesc = isIOS
        ? null
        : localizations.equivalentMonthlyDescription(
            formattedMonthlyEquivalentPrice,
          );
    final bool isActivePlan =
        widget.subscription.effectiveTier.planIndex == currentPlanLevel;

    return ScrollFog(
      scrollController: widget.scrollController ?? _fallbackScroll,
      topFogHeight: screenHeight * 0.04,
      bottomFogHeight: screenHeight * 0.07,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.metrics.maxScrollExtent < 5.0) {
            if (_scrollPhysics is! NeverScrollableScrollPhysics) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    _scrollPhysics = const NeverScrollableScrollPhysics();
                  });
                }
              });
            }
          } else {
            if (_scrollPhysics is NeverScrollableScrollPhysics) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    _scrollPhysics = const ClampingScrollPhysics();
                  });
                }
              });
            }
          }
          return false;
        },
        child: SingleChildScrollView(
          controller: widget.scrollController ?? _fallbackScroll,
          physics: _scrollPhysics,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Column(
              children: [
                ?widget.header,
                // Header Title
                FittedBox(
                  child: Text(
                    purchaseKey,
                    style: TextStyle(
                      fontSize: screenWidth * 0.1,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryColor.inverted,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                  ),
                ),
                SizedBox(height: verticalSpacingSmall),

                // Description Text
                FittedBox(
                  child: Text(
                    descriptionKey,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: screenWidth * 0.032,
                      color: AppColors.tertiaryColor,
                    ),
                  ),
                ),

                // Spacing (Replaces old logo area)
                SizedBox(height: verticalSpacingLarge),

                // --- Annual option ---
                _buildSubscriptionOption(
                  context: context,
                  localizations: localizations,
                  option: 'annual',
                  title:
                      "${localizations.annual} ${widget.planType.capitalize()}",
                  primaryDescription: annualPrimaryDesc,
                  secondaryDescription: annualSecondaryDesc,
                  isBestValue: true,
                  isSelected: widget.selectedBillingOption == 'annual',
                  isSubscribedPlan: isActivePlan,
                  activeSubscriptionOption: _activeBillingOption,
                ),

                SizedBox(height: verticalSpacingMedium),

                // --- Monthly option ---
                _buildSubscriptionOption(
                  context: context,
                  localizations: localizations,
                  option: 'monthly',
                  title:
                      "${localizations.monthly} ${widget.planType.capitalize()}",
                  primaryDescription: monthlyPrimaryDesc,
                  secondaryDescription: null,
                  isBestValue: false,
                  isSelected: widget.selectedBillingOption == 'monthly',
                  isSubscribedPlan: isActivePlan,
                  activeSubscriptionOption: _activeBillingOption,
                ),

                SizedBox(height: verticalSpacingLarge),
                ValueListenableBuilder<String>(
                  valueListenable: PlanCopy.active,
                  builder: (context, _, child) =>
                      _buildBenefitsList(context, localizations, widget.planType),
                ),
                SizedBox(height: verticalSpacingLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }

}

class _FadingBenefitItem extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final bool animate;

  const _FadingBenefitItem({
    required this.child,
    required this.delay,
    required this.animate,
  });

  @override
  State<_FadingBenefitItem> createState() => _FadingBenefitItemState();
}

class _FadingBenefitItemState extends State<_FadingBenefitItem> {
  bool _isVisible = false;
  double _yOffset = 10.0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      Timer(widget.delay, () {
        if (mounted) {
          setState(() {
            _isVisible = true;
            _yOffset = 0.0;
          });
        }
      });
    } else {
      _isVisible = true;
      _yOffset = 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 500),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _yOffset, 0),
        child: widget.child,
      ),
    );
  }
}
