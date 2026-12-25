part of '../view.dart';

extension _ChatEmptyStateStateSuggestions on _ChatEmptyStateState {
  Widget _buildFeatureButtons(
    BuildContext context,
    AppLocalizations l10n, {
    required double buttonHeight,
    required double buttonSpacing,
    required double rowSpacing,
    required double iconSize,
    required double fontSize,
    required double borderRadius,
  }) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    final horizontalPadding = screenWidth * 0.02;

    // Dynamic generation is routed by the server, independently of the
    // downloadable model catalog (which may still be loading or empty).
    final userProvider = context.read<UserProvider>();
    final subscription = userProvider.subscription;
    // Ultra tier, or any lifetime grant.
    final bool isUltra = subscription.isActive &&
        (subscription.tier == SubscriptionTier.ultra ||
            subscription.mode == SubscriptionMode.lifetime);

    // Affordability source: published lane costs + live balance/band
    // notifiers (server-published `creditLimits.operationCosts`).
    final credits = context.read<CreditsManager>();

    // Affordability is live: the balance and the access band broadcast on
    // ValueNotifiers, so the cards re-enable the moment a snapshot refills
    // (or drains) the account without waiting for a parent rebuild.
    return AnimatedBuilder(
      animation:
          Listenable.merge([credits.spendableNotifier, credits.accessNotifier]),
      builder: (context, _) => Padding(
      padding: EdgeInsets.only(
        left: horizontalPadding,
        right: horizontalPadding,
        top: buttonHeight * 0.15,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildBoxButton(
                  context,
                  width: null,
                  height: buttonHeight,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  borderRadius: borderRadius,
                  buttonSpacing: buttonSpacing,
                  iconPath: 'assets/icons/make.svg',
                  title: l10n.featureCreateImageTitle,
                  iconColor:
                      AppColors.background.inverted.withValues(alpha: 0.2),
                  // Disabled while the balance cannot cover the published
                  // image cost (or the band is not full); re-enabled
                  // reactively by the AnimatedBuilder above.
                  isDisabled: !credits.canGenerate('image'),
                  onTap: () => _handleGeneration(context, 'image'),
                ),
              ),
              SizedBox(width: buttonSpacing),
              Expanded(
                child: _buildBoxButton(
                  context,
                  width: null,
                  height: buttonHeight,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  borderRadius: borderRadius,
                  buttonSpacing: buttonSpacing,
                  iconPath: 'assets/icons/transition.svg',
                  title: l10n.featureCreateVideoTitle,
                  iconColor:
                      AppColors.background.inverted.withValues(alpha: 0.2),
                  // Ultra-only lane: a non-ultra user keeps the tappable
                  // tier upsell; an ultra user with an unaffordable balance
                  // gets the disabled affordance instead of arming a request
                  // the server will refuse.
                  isDisabled: isUltra && !credits.canGenerate('video'),
                  usePremiumStyle: !isUltra,
                  onTap: () => _handleGeneration(context, 'video'),
                ),
              ),
            ],
          ),
          SizedBox(height: rowSpacing),
          Row(
            children: [
              Expanded(
                child: _buildBoxButton(
                  context,
                  width: null,
                  height: buttonHeight,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  borderRadius: borderRadius,
                  buttonSpacing: buttonSpacing,
                  iconPath: 'assets/icons/voice.svg',
                  title: l10n.featureCreateMusicTitle,
                  iconColor:
                      AppColors.background.inverted.withValues(alpha: 0.2),
                  // Disabled while the balance cannot cover the published
                  // speech cost (audio maps to the server's 'speech' lane).
                  isDisabled: !credits.canGenerate('speech'),
                  onTap: () => _handleGeneration(context, 'music'),
                ),
              ),
              SizedBox(width: buttonSpacing),
              Expanded(
                child: _buildBoxButton(
                  context,
                  width: null,
                  height: buttonHeight,
                  iconSize: iconSize,
                  fontSize: fontSize,
                  borderRadius: borderRadius,
                  buttonSpacing: buttonSpacing,
                  iconPath: 'assets/icons/context.svg',
                  title: l10n.offlineUse,
                  iconColor:
                      AppColors.background.inverted.withValues(alpha: 0.2),
                  isDisabled: false,
                  // "Use Offline" must select a local offline model — never
                  // arm Web Search (the accidental coupling this button used
                  // to have). Empty chat opens the guided local setup.
                  onTap: () => showOfflineSetup(context),
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildBoxButton(
    BuildContext context, {
    double? width,
    required double height,
    required double iconSize,
    required double fontSize,
    required double borderRadius,
    required double buttonSpacing,
    required String iconPath,
    required String title,
    required Color iconColor,
    required bool isDisabled,
    required VoidCallback onTap,
    bool isPremiumFeature = false,
    bool usePremiumStyle = false,
  }) {
    if (usePremiumStyle) {
      return SizedBox(
        width: width,
        height: height,
        child: IgnorePointer(
          ignoring: isDisabled,
          child: Opacity(
              opacity: isDisabled ? 0.4 : 1,
              child: PremiumButton(
                  onTap: onTap,
                  label: title,
                  iconPath: iconPath,
                  height: height,
                  radius: borderRadius)),
        ),
      );
    }
    final horizontalPadding = MediaQuery.sizeOf(context).width * 0.018;

    final border = BorderRadius.circular(borderRadius);

    final innerContent = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          iconPath,
          width: CortexDesign.icon,
          height: CortexDesign.icon,
          colorFilter: ColorFilter.mode(
            AppColors.primaryColor.inverted,
            BlendMode.srcIn,
          ),
        ),
        SizedBox(width: buttonSpacing * 0.35),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.primaryColor.inverted,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (isPremiumFeature) ...[
                  SizedBox(width: buttonSpacing * 0.2),
                  SvgPicture.asset(
                    'assets/icons/sparkle.svg',
                    width: CortexDesign.icon,
                    height: CortexDesign.icon,
                    colorFilter: ColorFilter.mode(
                      AppColors.primaryColor.inverted,
                      BlendMode.srcIn,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    final innerContainer = Ink(
      width: width,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      decoration: BoxDecoration(
        color: CortexGlass.fill,
        border: Border.all(
          color: CortexGlass.line,
          width: 0.5,
        ),
        borderRadius: border,
      ),
      child: innerContent,
    );

    return Opacity(
      opacity: isDisabled ? 0.4 : 1.0,
      child: GlassClip(
        radius: border,
        child: Material(
          color: Colors.transparent,
          borderRadius: border,
          child: InkWell(
            borderRadius: border,
            onTap: isDisabled ? null : onTap,
            splashColor: iconColor.withValues(alpha: 0.14),
            highlightColor: iconColor.withValues(alpha: 0.06),
            child: innerContainer,
          ),
        ),
      ),
    );
  }

  void _handleGeneration(BuildContext context, String targetType) {
    if (targetType == 'video') {
      final userProvider = context.read<UserProvider>();
      if (userProvider.isAnonymous) {
        navigateToScreen(const UpgradeAccountScreen(showLoginFirst: true),
            direction: const Offset(0, 1));
        return;
      }
      final subscription = userProvider.subscription;
      final bool isUltra = subscription.isActive &&
          (subscription.tier == SubscriptionTier.ultra ||
              subscription.mode == SubscriptionMode.lifetime);
      if (!isUltra) {
        navigateToScreen(const FundsScreen(initialPlanType: 'ultra'),
            direction: const Offset(1.0, 0.0));
        return;
      }
    }

    // Credit band gate (all target types): media is refused server-side
    // while credits are negative and nothing is sendable at or below the
    // floor, mirroring evaluateCreditPolicy. Only the full band arms a
    // generation intent; otherwise the greeting cards route to Funds so the
    // user can top up instead of arming a request that cannot go out.
    final credits = context.read<CreditsManager>();
    if (credits.accessNotifier.value != CreditAccess.full) {
      navigateToScreen(const FundsScreen(), direction: const Offset(1.0, 0.0));
      return;
    }

    // Per-operation affordability gate: even the full band can be too thin
    // for a lane's published default charge (operationCosts — e.g. video's
    // 500-credit default against a small balance). Mirrors the
    // FeatureSheet gate; the server routes audio generation to its
    // 'speech' lane. Fail-open inside canGenerate keeps pre-publication
    // user documents working — the server stays the final gate.
    if (!credits.canGenerate(
        targetType == 'audio' || targetType == 'music' ? 'speech' : targetType)) {
      navigateToScreen(const FundsScreen(), direction: const Offset(1.0, 0.0));
      return;
    }

    // Activates the matching input feature (like a Features sheet selection)
    // instead of sending directly. The server receives only a generation
    // key on send; no prefix is determined here.
    setGenerationFeatureMode(context, targetType: targetType);
  }

  void _showOfflinePrompt(BuildContext context) {
    final local = context.read<ModelLocalStateProvider>();
    final catalog = context.read<ModelCatalogProvider>();
    final l10n = AppLocalizations.of(context)!;

    // One canonical definition of "an installed offline model exists" (see
    // hasInstalledOfflineModel in chat/services/select.dart).
    final hasOfflineModels =
        hasInstalledOfflineModel(catalog.allModels, local);

    if (!hasOfflineModels) return;

    showCortexDialog(
      context: context,
      builder: (ctx) => AlertDialog(shape:CortexGlass.shape,backgroundColor:CortexGlass.dialog,
        title: Text(l10n.noInternetConnection),
        content: Text(l10n.useOfflineDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              handleUseOfflineAction(context);
            },
            child: Text(l10n.useOffline),
          ),
        ],
      ),
    );
  }
}
