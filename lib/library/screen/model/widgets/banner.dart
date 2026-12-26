import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/library/screen/model/widgets/banner.dart

import 'package:cortex/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../../../../../funds/funds.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../navigation.dart';
import '../../../../../theme.dart';
import '../../../providers/details.dart';

/// A widget that displays a stack of warning banners.
/// Maintains the
/// session-long dismissal state of the experimental banner.
class WarningOverlays extends StatefulWidget {
  final ModelDetailProvider provider;

  const WarningOverlays({super.key, required this.provider});

  @override
  State<WarningOverlays> createState() => _WarningOverlaysState();
}

class _WarningOverlaysState extends State<WarningOverlays> {
  static bool _experimentalBannerDismissed = false;
  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final provider = widget.provider;
    final mainModel = provider.mainModel;
    final ready = !provider.isLoading && mainModel != null;
    Widget slot(String key, Widget? banner) => AnimatedSwitcher(
      duration: CortexMotion.of(context, const Duration(milliseconds: 220)),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.bottomCenter,
        child: FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .75), end: Offset.zero)
                .animate(animation),
            child: child,
          ),
        ),
      ),
      child: banner == null ? null : Padding(
        key: ValueKey(key),
        padding: const EdgeInsets.only(top: 8),
        child: LiquidGlassPanel(
          borderRadius: BorderRadius.circular(22),
          child: banner,
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width * .04),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        slot('premium', ready && provider.shouldShowPremiumWarning
            ? _buildPremiumWarningBanner(localizations) : null),
        slot('language', ready && !mainModel.isFullyLocalized
            ? _buildLocalizationWarningBanner(localizations) : null),
        slot('offline', ready && !mainModel.isServerSide && !_experimentalBannerDismissed
            ? _buildExperimentalWarningBanner(localizations) : null),
      ]),
    );
  }

  /// Builds the tappable premium banner inside the shared glass surface.
  Widget _buildPremiumWarningBanner(AppLocalizations localizations) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    const double borderThickness = 2.0;
    final double borderRadius = 22.0;
    final double internalPaddingVertical = screenWidth * 0.03;
    final double internalPaddingHorizontal = screenWidth * 0.04;
    final double titleFontSize = screenWidth * 0.038;
    final double descriptionFontSize = screenWidth * 0.033;

    return Padding(
      padding: const EdgeInsets.all(borderThickness),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius - borderThickness),
        child: InkWell(
          onTap: () {
            CortexHaptics.lightImpact();
            navigateToScreen(
              const FundsScreen(),
              direction: const Offset(0.0, 1.0),
            );
          },
          borderRadius: BorderRadius.circular(borderRadius - borderThickness),
          child: Container(
            padding: EdgeInsets.symmetric(
              vertical: internalPaddingVertical,
              horizontal: internalPaddingHorizontal,
            ),
            child: Row(
              children: [
                SvgPicture.asset(
                  height: CortexDesign.icon,
                  'assets/icons/sparkle.svg',
                  colorFilter: ColorFilter.mode(
                    AppColors.primaryColor.inverted,
                    BlendMode.srcIn,
                  ),
                  width: CortexDesign.icon,
                ),
                SizedBox(width: internalPaddingHorizontal),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localizations.premiumModelNoticeTitle,
                        style: TextStyle(
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryColor.inverted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        localizations.premiumModelNoticeDescription,
                        style: TextStyle(
                          fontSize: descriptionFontSize,
                          color: AppColors.primaryColor.inverted.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Builds a generic warning banner with a consistent, responsive design.
  Widget _buildWarningBanner(AppLocalizations localizations, String text) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    const double borderThickness = 1.0;
    final double borderRadius = 22.0;
    final double internalPaddingVertical = screenWidth * 0.03;
    final double internalPaddingHorizontal = screenWidth * 0.04;
    final double textFontSize = screenWidth * 0.035;

    return Container(
      padding: const EdgeInsets.all(borderThickness),

      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius - borderThickness),
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: internalPaddingVertical,
            horizontal: internalPaddingHorizontal,
          ),
          child: Row(
            children: [
              SvgPicture.asset(
                height: CortexDesign.icon,
                'assets/icons/warning.svg',
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted,
                  BlendMode.srcIn,
                ),
                width: CortexDesign.icon,
              ),
              SizedBox(width: internalPaddingHorizontal),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: textFontSize,
                    color: AppColors.primaryColor.inverted.withValues(
                      alpha: 0.9,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the specific banner for localization warnings.
  Widget _buildLocalizationWarningBanner(AppLocalizations localizations) {
    return _buildWarningBanner(
      localizations,
      localizations.localizationWarning,
    );
  }

  Widget _buildExperimentalWarningBanner(AppLocalizations localizations) {
    void dismiss() {
      if (!_experimentalBannerDismissed && mounted) {
        setState(() => _experimentalBannerDismissed = true);
      }
    }
    return GestureDetector(
        onVerticalDragEnd: (event) {
          if ((event.primaryVelocity ?? 0) > 0) dismiss();
        },
        onTap: () {
          CortexHaptics.lightImpact();
          dismiss();
        },
        child: _buildWarningBanner(
          localizations,
          localizations.experimentalOfflineWarning,
        ),
    );
  }
}
