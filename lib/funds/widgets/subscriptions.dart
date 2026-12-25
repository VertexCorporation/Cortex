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

extension StringVariant on String {
  String capitalize() {
    if (isEmpty) return "";
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}

class SubscriptionContentWidget extends StatefulWidget {
  final String planType;
  final bool compact;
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

  Widget _buildSubscriptionOption({
    required BuildContext context,
    required AppLocalizations localizations,
    required String option,
    required String title,
    required String primaryDescription,
    required String? secondaryDescription,
    required bool isBestValue,
    required bool isSelected,
    required bool isSubscribedPlan,
    required String activeSubscriptionOption,
  }) {
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width.clamp(0.0, 500.0);
    final screenHeight = screenSize.height;

    final bool isVirtualSubscription =
        widget.subscription.isActive &&
        widget.subscription.mode == SubscriptionMode.lifetime;
    final bool isEffectivelyDisabled =
        !isVirtualSubscription &&
        isSubscribedPlan &&
        activeSubscriptionOption == 'annual' &&
        option == 'monthly';
    final bool showCheckmark =
        isSubscribedPlan &&
        (isVirtualSubscription || activeSubscriptionOption == option);

    Widget buildBadge({
      required Color backgroundColor,
      required Color textColor,
      required String text,
    }) {
      return Container(
        padding: EdgeInsets.symmetric(
          vertical: screenHeight * 0.005,
          horizontal: screenWidth * 0.02,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.premium, width: 0.2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: screenWidth * 0.025,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      );
    }

    final content = AnimatedContainer(
      width: double.infinity,
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: widget.compact ? Colors.transparent : AppColors.background,
        borderRadius: BorderRadius.circular(CortexDesign.cardRadius),
        border: Border.all(
          color: isSelected
              ? AppColors.primaryColor.inverted
              : AppColors.border,
          width: isSelected ? 2.0 : 1.0,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: screenHeight * 0.015,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: screenWidth * 0.05,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryColor.inverted,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.006),

                  // Primary line
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      primaryDescription,
                      style: TextStyle(
                        fontSize: screenWidth * 0.035,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tertiaryColor,
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                  ),

                  // Secondary line
                  if (secondaryDescription != null) ...[
                    SizedBox(height: screenHeight * 0.004),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        secondaryDescription,
                        style: TextStyle(
                          fontSize: screenWidth * 0.025,
                          color: AppColors.tertiaryColor.withValues(
                            alpha: 0.85,
                          ),
                        ),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: screenWidth * 0.02),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: showCheckmark
                  ? Container(
                      key: const ValueKey('checkmark'),
                      alignment: Alignment.center,
                      width: screenWidth * 0.17,
                      child: SvgPicture.asset(
                        'assets/icons/checkmark.svg',
                        colorFilter: ColorFilter.mode(
                          AppColors.primaryColor.inverted,
                          BlendMode.srcIn,
                        ),
                        width: CortexDesign.icon,
                        height: CortexDesign.icon,
                      ),
                    )
                  : SizedBox(
                      key: const ValueKey('badges'),
                      width: screenWidth * 0.2,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Visibility(
                            visible: isBestValue,
                            maintainSize: false,
                            maintainAnimation: true,
                            maintainState: true,
                            child: buildBadge(
                              backgroundColor: AppColors.primaryColor.inverted,
                              textColor: AppColors.primaryColor,
                              text: localizations.bestValue,
                            ),
                          ),
                          if (widget.isSpecialOfferActive)
                            buildBadge(
                              backgroundColor: AppColors.premium.withValues(
                                alpha: 0.15,
                              ),
                              textColor: AppColors.premium,
                              text: localizations.exclusiveOffer,
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isEffectivelyDisabled ? 0.4 : 1.0,
      child: GestureDetector(
        onTap: isEffectivelyDisabled
            ? null
            : () {
                CortexHaptics.lightImpact();
                widget.onBillingOptionChanged(option);
              },
        child: Stack(
          children: [
            content,
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CortexDesign.cardRadius),
                child: AnimatedBuilder(
                  animation: _shineAnimation,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(
                      MediaQuery.of(context).size.width * _shineAnimation.value,
                      0,
                    ),
                    child: child,
                  ),
                  child: Container(
                    width: screenWidth * 0.25,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          AppColors.secondaryColor.withValues(alpha: 0.0),
                          AppColors.secondaryColor.withValues(alpha: 0.5),
                          AppColors.secondaryColor.withValues(alpha: 0.0),
                        ],
                        stops: const [0.4, 0.5, 0.6],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _integrationBenefit(BuildContext context, String planType) {
    final language = Localizations.localeOf(context).languageCode;
    const copy = <String, Map<String, List<String>>>{
      'en': {'plans': ['Plugin usage', 'More plugin usage', 'Advanced plugin usage', 'Unlimited plugin usage']},
      'tr': {'plans': ['Eklenti kullanımı', 'Daha fazla eklenti kullanımı', 'Gelişmiş eklenti kullanımı', 'Sınırsız eklenti kullanımı']},
      'de': {'plans': ['Plugin-Nutzung', 'Mehr Plugin-Nutzung', 'Erweiterte Plugin-Nutzung', 'Unbegrenzte Plugin-Nutzung']},
      'es': {'plans': ['Uso de complementos', 'Más uso de complementos', 'Uso avanzado de complementos', 'Uso ilimitado de complementos']},
      'fr': {'plans': ['Utilisation des extensions', 'Plus d’utilisation des extensions', 'Utilisation avancée des extensions', 'Utilisation illimitée des extensions']},
      'it': {'plans': ['Uso dei plugin', 'Più utilizzo dei plugin', 'Uso avanzato dei plugin', 'Uso illimitato dei plugin']},
      'pt': {'plans': ['Uso de plugins', 'Mais uso de plugins', 'Uso avançado de plugins', 'Uso ilimitado de plugins']},
      'ru': {'plans': ['Использование плагинов', 'Больше использования плагинов', 'Расширенное использование плагинов', 'Безлимитное использование плагинов']},
      'ar': {'plans': ['استخدام الإضافات', 'استخدام أكبر للإضافات', 'استخدام متقدم للإضافات', 'استخدام غير محدود للإضافات']},
      'zh': {'plans': ['插件使用', '更多插件使用', '高级插件使用', '无限插件使用']},
      'ja': {'plans': ['プラグイン利用', 'より多くのプラグイン利用', '高度なプラグイン利用', '無制限のプラグイン利用']},
      'ko': {'plans': ['플러그인 사용', '더 많은 플러그인 사용', '고급 플러그인 사용', '무제한 플러그인 사용']},
      'nl': {'plans': ['Plug-ingebruik', 'Meer plug-ingebruik', 'Geavanceerd plug-ingebruik', 'Onbeperkt plug-ingebruik']},
      'sv': {'plans': ['Tilläggsanvändning', 'Mer tilläggsanvändning', 'Avancerad tilläggsanvändning', 'Obegränsad tilläggsanvändning']},
      'no': {'plans': ['Bruk av programtillegg', 'Mer bruk av programtillegg', 'Avansert bruk av programtillegg', 'Ubegrenset bruk av programtillegg']},
      'id': {'plans': ['Penggunaan plugin', 'Lebih banyak penggunaan plugin', 'Penggunaan plugin lanjutan', 'Penggunaan plugin tanpa batas']},
      'hi': {'plans': ['प्लगइन उपयोग', 'अधिक प्लगइन उपयोग', 'उन्नत प्लगइन उपयोग', 'असीमित प्लगइन उपयोग']},
      'hu': {'plans': ['Bővítményhasználat', 'Több bővítményhasználat', 'Fejlett bővítményhasználat', 'Korlátlan bővítményhasználat']},
      'cs': {'plans': ['Používání doplňků', 'Více používání doplňků', 'Pokročilé používání doplňků', 'Neomezené používání doplňků']},
      'az': {'plans': ['Əlavə istifadəsi', 'Daha çox əlavə istifadəsi', 'Təkmil əlavə istifadəsi', 'Limitsiz əlavə istifadəsi']},
    };
    final plans = copy[language]?['plans'] ?? copy['en']!['plans']!;
    final index = switch (planType) {
      'plus' => 1,
      'pro' => 2,
      'ultra' => 3,
      _ => 0,
    };
    return plans[index];
  }

  Widget _buildBenefitsList(
    BuildContext context,
    AppLocalizations localizations,
    String planType,
  ) {
    final screenWidth = MediaQuery.of(context).size.width.clamp(0.0, 500.0);
    final double horizontalPadding = screenWidth * 0.06;
    final pluginBenefit = _integrationBenefit(context, planType);

    // Benefits that should be highlighted when special offer is active
    final highlightedBenefits = {
      localizations.benefit7, // More Usage Limits
      localizations.benefit10, // More Attachments
    };

    List<String> benefits = [];
    if (planType == 'plus') {
      benefits = [
        localizations.benefit1,
        localizations.benefit3,
        localizations.benefit5,
        localizations.benefit4,
        localizations.benefit7,
        pluginBenefit,
        localizations.benefit9,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    } else if (planType == 'pro') {
      benefits = [
        localizations.oldBenefits,
        pluginBenefit,
        localizations.benefit5,
        localizations.benefit1,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefit7,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    } else if (planType == 'ultra') {
      benefits = [
        localizations.oldBenefits,
        pluginBenefit,
        localizations.benefitVideoGeneration,
        localizations.benefit8,
        localizations.benefit1,
        localizations.benefit5,
        localizations.benefit10,
        localizations.benefit11,
        localizations.benefit7,
        localizations.benefitPremiumModels,
        localizations.benefitMoreVoiceChat,
      ];
    }

    final language = Localizations.localeOf(context).languageCode;
    final copy = PlanCopy.local(language);
    final factor = switch (planType) {
      'plus' => const {'en','zh','ja','ko','hi'}.contains(language) ? '2.5' : '2,5',
      'pro' => '5',
      _ => '25',
    };
    final limit = activeTaskLimit(SubscriptionTier.fromValue(planType));
    final allowance = copy[0].replaceFirst('#', factor);
    final tasks = copy[1].replaceFirst('#', '$limit');
    benefits = PlanCopy.resolve(PlanCopy.active.value, language, planType, [
      allowance, tasks, localizations.benefitPremiumModels, pluginBenefit,
      ...benefits.where((b) => b != localizations.benefit1 &&
          b != localizations.benefit7 && b != localizations.benefitPremiumModels &&
          b != pluginBenefit),
    ], {
      '@plugins': pluginBenefit,
      '@models': localizations.benefitPremiumModels,
      '@voice': localizations.benefitMoreVoiceChat,
      '@attachments': localizations.benefit10,
      '@video': localizations.benefitVideoGeneration,
    });
    if (widget.compact) benefits = benefits.take(4).toList();
    final bool shouldAnimate = widget.animateBenefits;

    if (shouldAnimate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onBenefitsAnimated();
      });
    }

    return Wrap(
      alignment: WrapAlignment.center,
      runAlignment: WrapAlignment.center,
      spacing: screenWidth * 0.012,
      runSpacing: screenWidth * 0.057,
      children: benefits.asMap().entries.map((entry) {
        final int index = entry.key;
        final String benefit = entry.value;

        // Check if this benefit should be highlighted
        final bool isHighlighted =
            widget.isSpecialOfferActive &&
            (highlightedBenefits.contains(benefit) || benefit == allowance);
        final Color benefitColor = isHighlighted
            ? AppColors.premium
            : AppColors.primaryColor.inverted;

        final benefitContent = SizedBox(
          width:
              (screenWidth - (horizontalPadding * 2) - (screenWidth * 0.02)) /
              2,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SvgPicture.asset(
                'assets/icons/checkmark.svg',
                width: CortexDesign.icon,
                height: CortexDesign.icon,
                colorFilter: ColorFilter.mode(benefitColor, BlendMode.srcIn),
              ),
              SizedBox(width: screenWidth * 0.03),
              Expanded(
                child: Text(
                  benefit,
                  style: TextStyle(
                    fontSize: screenWidth * 0.034,
                    fontWeight: isHighlighted
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: benefitColor,
                  ),
                ),
              ),
            ],
          ),
        );

        return _FadingBenefitItem(
          animate: shouldAnimate,
          delay: Duration(milliseconds: 200 + (index * 120)),
          child: benefitContent,
        );
      }).toList(),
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
