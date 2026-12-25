part of '../funds.dart';

extension _FundsScreenViewStateLayout on _FundsScreenViewState {
  Widget _buildErrorScreen(BuildContext context, String message) {
    final localizations = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.of(context).size;
    return Container(
      color: _sheet ? Colors.transparent : AppColors.background,
      child: SafeArea(
        key: const ValueKey('error_screen'),
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: screenSize.width * 0.05,
              vertical: screenSize.height * 0.01),
          child: Column(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.asset(
                      height: CortexDesign.icon,
                      'assets/icons/warning.svg',
                      width: CortexDesign.icon,
                      colorFilter: ColorFilter.mode(
                          AppColors.septenaryColor, BlendMode.srcIn),
                    ),
                    SizedBox(height: screenSize.height * 0.04),
                    Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: screenSize.width * 0.05),
                      child: Text(
                        message,
                        style: TextStyle(
                            color: AppColors.primaryColor.inverted,
                            fontSize: screenSize.width * 0.045,
                            height: 1.4),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    SizedBox(height: screenSize.height * 0.05),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryColor.inverted
                            .withValues(alpha: 0.1),
                        foregroundColor: AppColors.primaryColor.inverted,
                        padding: EdgeInsets.symmetric(
                            horizontal: screenSize.width * 0.1,
                            vertical: screenSize.height * 0.018),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.0)),
                      ),
                      onPressed: _refreshing ? null : _refresh,
                      child: Text(localizations.retry,
                          style: TextStyle(
                              fontSize: screenSize.width * 0.04,
                              fontWeight: FontWeight.bold)),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, FundsBackend backend) {
    final localizations = AppLocalizations.of(context)!;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final double topPadding = MediaQuery.paddingOf(context).top;

    if (!backend.isLoading && _isSpecialOfferChecked && !_isContentLoaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateView(() {
            _isContentLoaded = true;
            _contentOffset = Offset.zero;
          });
        }
      });
    }

    // Determine visual active state locally to ensure instant UI update when timer hits 0
    // even if backend state lags slightly.
    final bool isOfferVisuallyActive =
        !backend.subscription.isPaid &&
            backend.isSpecialOfferActive &&
            _countdownNotifier.value.isNotEmpty;

    return AnimatedSlide(
      key: const ValueKey('main_content'),
      offset: _contentOffset,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _isContentLoaded ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 500),
        child: Column(
          children: [
            if (!_sheet) SizedBox(height: topPadding + kToolbarHeight),
            ValueListenableBuilder<String>(
              valueListenable: _countdownNotifier,
              builder: (context, countdownText, _) => _buildFixedDiscountBadge(
                context, screenWidth, countdownText),
            ),
            SizedBox(height: screenHeight * 0.015),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                children: [
                  for (int i = 0; i < _planTypes.length; i++)
                    SubscriptionContentWidget(
                      planType: _planTypes[i],
                      compact: _sheet,
                      availableProducts: backend.subscriptionProducts,
                      selectedBillingOption:
                          _selectedBillingOptions[_planTypes[i]]!,
                      subscription: _uiSubscription,
                      onBillingOptionChanged: (newOption) {
                        _updateView(() {
                          _selectedBillingOptions[_planTypes[i]] = newOption;
                        });
                      },
                      scrollController: _scrollControllers[i],
                      animateBenefits: !_hasAnyBenefitListAnimated,
                      onBenefitsAnimated: () {
                        if (!_hasAnyBenefitListAnimated) {
                          _updateView(() {
                            _hasAnyBenefitListAnimated = true;
                          });
                        }
                      },
                      // Pass visual state so children revert colors when timer dies
                      isSpecialOfferActive: isOfferVisuallyActive,
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                  screenWidth * 0.06,
                  screenHeight * 0.01,
                  screenWidth * 0.06,
                  screenHeight * 0.02 + MediaQuery.of(context).padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPageIndicator(screenWidth),
                  SizedBox(height: screenHeight * 0.02),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    transformAlignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..scaleByDouble(
                        backend.isPurchasePending ? 0.98 : 1.0,
                        backend.isPurchasePending ? 0.98 : 1.0,
                        backend.isPurchasePending ? 0.98 : 1.0,
                        1.0,
                      ),
                    child: ElevatedButton(
                      onPressed: (backend.isPurchasePending ||
                              (_isEmulator && !backend.isTestPurchaseAvailable))
                          ? null
                          : () {
                              CortexHaptics.lightImpact();
                              _onPrimaryButtonPressed();
                            },
                      style: ElevatedButton.styleFrom(
                        foregroundColor: AppColors.primaryColor,
                        backgroundColor: AppColors.primaryColor.inverted,
                        disabledBackgroundColor: AppColors.primaryColor.inverted
                            .withValues(alpha: 0.6),
                        disabledForegroundColor:
                            AppColors.primaryColor.withValues(alpha: 0.6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30)),
                        padding:
                            EdgeInsets.symmetric(vertical: screenHeight * 0.02),
                        minimumSize: Size(double.infinity, screenHeight * 0.06),
                        splashFactory: backend.isPurchasePending
                            ? NoSplash.splashFactory
                            : InkSplash.splashFactory,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (backend.isPurchasePending)
                            SizedBox(
                              width: screenWidth * 0.05,
                              height: screenWidth * 0.05,
                              child: ActionShimmer(color: AppColors.primaryColor),
                            )
                          else ...[
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              layoutBuilder: (currentChild, previousChildren) {
                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    ...previousChildren,
                                    ?currentChild,
                                  ],
                                );
                              },
                              child: _buildButtonText(
                                  context, backend, screenWidth),
                            ),
                            if (backend.isTestPurchaseAvailable) ...[
                              SizedBox(height: screenHeight * 0.002),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    localizations.testModeInfo,
                                    textAlign: TextAlign.center,
                                    maxLines: 3,
                                    style: TextStyle(
                                      fontSize: screenWidth * 0.025,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.primaryColor
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ),
                              ),
                            ] else if (_isEmulator) ...[
                              SizedBox(height: screenHeight * 0.002),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: screenWidth * 0.04),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    localizations.emulatorModeWarning,
                                    textAlign: TextAlign.center,
                                    maxLines: 3,
                                    style: TextStyle(
                                      fontSize: screenWidth * 0.025,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.primaryColor
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ),
                              ),
                            ]
                          ]
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.002),
                  TextButton(
                    onPressed: backend.isPurchasePending || backend.isRestoringPurchases
                        ? null
                        : () async {
                            CortexHaptics.lightImpact();
                            if (_sheet) {
                            navigateToScreen(
                              FundsScreen(initialPlanType: _planTypes[_currentPage],
                                initialBilling: _selectedBillingOptions[_planTypes[_currentPage]]),
                              direction: const Offset(1, 0),
                              fullScreen: true,
                              isReplace: true,
                            );
                            return;
                          }
                          await backend.restorePurchases();
                          },
                    child: backend.isRestoringPurchases
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primaryColor.inverted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(localizations.restoringPurchases),
                            ],
                          )
                        : Text(
                            _sheet
                              ? PlanCopy.local(Localizations.localeOf(context).languageCode)[2]
                              : localizations.restorePurchases,
                            style: TextStyle(
                              color: AppColors.primaryColor.inverted,
                              fontSize: screenWidth * 0.035,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                    ),

                  SizedBox(height: screenHeight * 0.002),
                  TextButton(
                    onPressed: () {
                      CortexHaptics.lightImpact();
                      _showTermsAndConditions();
                    },
                    style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      AppLocalizations.of(context)!
                          .termsOfServiceAndPrivacyPolicyWarning,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.tertiaryColor,
                          fontSize: screenWidth * 0.027),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
