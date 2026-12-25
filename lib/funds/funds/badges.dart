part of '../funds.dart';

extension _FundsScreenViewStateBadges on _FundsScreenViewState {
  Widget _buildFixedDiscountBadge(
      BuildContext context, double screenWidth, String countdownText) {
    final backend = Provider.of<FundsBackend>(context, listen: false);
    // Rely on countdown text being present to show special offer badge
    final bool showSpecialOffer = !backend.subscription.isPaid &&
        backend.isSpecialOfferActive &&
        countdownText.isNotEmpty;

    bool showFreeTrialBadge = false;
    if (!showSpecialOffer &&
        _planTypes[_currentPage] == 'pro' &&
        !_isEmulator &&
        !backend.subscription.isPaid) {
      try {
        final proMonthly = backend.subscriptionProducts
            .firstWhere((p) => p.id == FundsBackend.monthlySubscriptionPro);
        if (getTrialInfo(proMonthly) != null) {
          showFreeTrialBadge = true;
        } else {
          final proAnnual = backend.subscriptionProducts
              .firstWhere((p) => p.id == FundsBackend.annualSubscriptionPro);
          if (getTrialInfo(proAnnual) != null) {
            showFreeTrialBadge = true;
          }
        }
      } catch (_) {}
    }

    final bool showBadge = showSpecialOffer || showFreeTrialBadge;

    final scale = (screenWidth / 375.0).clamp(0.85, 1.2);
    final badgeHeight = 36.0 * scale;
    final fontSize = 13.0 * scale;
    final paddingH = 14.0 * scale;
    final gap = 6.0 * scale;
    final borderRadius = 36.0 * scale;
    final borderWidth = 0.8 * scale;

    final baseColor = AppColors.premium.withValues(alpha: 0.15);
    final contentColor = AppColors.premium;
    final borderColor = baseColor.withValues(alpha: 0.8);
    final localizations = AppLocalizations.of(context)!;
    final String badgeText = showSpecialOffer
        ? (backend.isWelcomeOffer
            ? localizations.welcomeOfferBadge(countdownText)
            : localizations.exclusiveOfferBadge(countdownText))
        : localizations.freePlan('Pro');

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      switchInCurve: Curves.easeOutBack,
      // More dramatic exit when time runs out
      switchOutCurve: Curves.easeInBack,
      transitionBuilder: (child, animation) {
        return SizeTransition(
          sizeFactor: animation,
          alignment: Alignment.center,
          child: FadeTransition(
            opacity: animation,
            child: child,
          ),
        );
      },
      child: showBadge
          ? ClipRRect(
              key: const ValueKey('welcomeOfferBadge'),
              borderRadius: BorderRadius.circular(borderRadius),
              child: Container(
                height: badgeHeight,
                padding: EdgeInsets.symmetric(horizontal: paddingH),
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(color: borderColor, width: borderWidth),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/sparkle.svg',
                      colorFilter:
                          ColorFilter.mode(contentColor, BlendMode.srcIn),
                      width: CortexDesign.icon,
                      height: CortexDesign.icon,
                    ),
                    SizedBox(width: gap),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: child,
                        ),
                        child: OverflowText(
                          text: badgeText,
                          // Key changes every second for fade effect
                          key: ValueKey(showSpecialOffer
                              ? countdownText
                              : 'freeTrialBadge'),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: fontSize,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.5,
                            color: contentColor,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(key: ValueKey('empty')),
    );
  }

  void _onPageChanged(int newPageIndex) {
    if (_currentPage != newPageIndex) {
      _updateView(() {
        _currentPage = newPageIndex;
      });
    }
  }

  Widget _buildPageIndicator(double screenWidth) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_planTypes.length, (index) {
        final bool isSelected = _currentPage == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.01),
          width: isSelected ? screenWidth * 0.06 : screenWidth * 0.022,
          height: screenWidth * 0.022,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(screenWidth * 0.022),
            color: isSelected
                ? AppColors.primaryColor.inverted
                : AppColors.primaryColor.inverted.withValues(alpha: 0.5),
          ),
        );
      }),
    );
  }

  Widget _buildButtonText(
      BuildContext context, FundsBackend backend, double screenWidth) {
    final localizations = AppLocalizations.of(context)!;
    final textStyle = TextStyle(
        fontSize: screenWidth * 0.042,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryColor);

    final planIndex = _currentPage;
    final currentPlanLevel = _currentPage + 1;
    final currentPlanType = _planTypes[planIndex];
    final selectedBillingOption = _selectedBillingOptions[currentPlanType]!;

    // Simulated flow: an active test entitlement on the exact matching plan
    // card is cancelled immediately. Lower-tier cards must NOT show the test
    // cancel CTA — they fall through to normal purchase / manage text.
    if (backend.isTestPurchaseAvailable &&
        _uiSubscription.isTestEntitlement &&
        _uiSubscription.isActive &&
        _uiActiveSubscriptionLevel == currentPlanLevel) {
      return Text(localizations.testSubscriptionManage,
          key: ValueKey('test-cancel-$currentPlanType'), style: textStyle);
    }

    if (_uiActiveSubscriptionLevel > currentPlanLevel) {
      return Text(localizations.manageSubscription,
          key: ValueKey('downgrade-$currentPlanType'), style: textStyle);
    }

    final isTierUpgrade = _uiActiveSubscriptionLevel != 0 &&
        _uiActiveSubscriptionLevel < currentPlanLevel;
    final isBillingUpgrade = _uiActiveSubscriptionLevel == currentPlanLevel &&
        selectedBillingOption == 'annual' &&
        _uiActiveSubscriptionOption == 'monthly';

    if (isTierUpgrade || isBillingUpgrade) {
      return Text(localizations.upgradeSubscription,
          key: ValueKey('upgrade-$currentPlanType-$selectedBillingOption'),
          style: textStyle);
    }
    if (_uiActiveSubscriptionLevel == currentPlanLevel &&
        selectedBillingOption == _uiActiveSubscriptionOption) {
      return Text(localizations.manageSubscription,
          key: ValueKey('cancel-$currentPlanType'), style: textStyle);
    }

    final planDisplayName = currentPlanType.capitalize();
    final billingName = selectedBillingOption == 'annual'
        ? localizations.annual
        : localizations.monthly;
    final fullPlanName = "$planDisplayName $billingName";
    return Text(
      localizations.purchasePlan(fullPlanName),
      key: ValueKey('purchase-$currentPlanType-$selectedBillingOption'),
      style: textStyle,
      textAlign: TextAlign.center,
    );
  }
}
