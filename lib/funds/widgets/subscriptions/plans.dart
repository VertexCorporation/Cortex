part of '../subscriptions.dart';

extension _SubscriptionContentWidgetStatePlans on _SubscriptionContentWidgetState {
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
}
