import 'package:cortex/brand/icon.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/settings/sections/settings.dart

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../sheet.dart';
import '../widgets/panel.dart';
import '../../l10n/app_localizations.dart';
import '../../notifications/introvert.dart';
import '../../shake.dart';
import '../../theme.dart';
import '../../webview.dart';
import '../providers/general.dart';
import '../widgets/grouped_button.dart';
import '../providers/actions.dart';

import 'package:cortex/invite.dart';
import 'package:cortex/meet.dart';

/// A widget that displays the main settings and information section.
///
/// This component provides access to informational pages (Help, ToS, Privacy),
/// app-related actions (Share, Rate), and user actions like redeeming a code.
/// It delegates complex stateful actions to providers and manages its own
/// local UI state, like animation controllers for dialogs.
class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key});

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection>
    with TickerProviderStateMixin {
  late final AnimationController _redeemCodeShakeController;

  @override
  void initState() {
    super.initState();
    _redeemCodeShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void dispose() {
    _redeemCodeShakeController.dispose();
    super.dispose();
  }

  /// Launches the given URL in an external application.
  Future<void> _launchURL(BuildContext context, String url) async {
    final notificationService = context.read<IntrovertNotificationService>();
    final appLocalizations = AppLocalizations.of(context)!;
    if (!await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    )) {
      notificationService.showNotification(
        message: appLocalizations.anErrorOccurred,
        type: NotificationType.error,
      );
    }
  }

  /// Displays the "Redeem Code" dialog, driven by `SettingsActionProvider`.
  Future<void> _showRedeemCodeDialog(BuildContext context) async {
    final actions = context.read<SettingsActionProvider>();
    final general = context.read<SettingsGeneralProvider>();
    final l = AppLocalizations.of(context)!;
    String value = '';
    String? error;
    await showPreferencePanel<void>(
      context,
      l.creatorTag,
      (_) => StatefulBuilder(
        builder: (ctx, refresh) {
          final busy = ctx.watch<SettingsActionProvider>().isRedeemingCode;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.enterYourTag),
              const SizedBox(height: 14),
              ShakeWidget(
                controller: _redeemCodeShakeController,
                child: TextField(
                  enabled: !busy,
                  onChanged: (v) => value = v.trim(),
                  decoration: InputDecoration(
                    labelText: l.support,
                    errorText: error,
                  ),
                ),
              ),
              PanelButton(
                l.support,
                busy
                    ? null
                    : () async {
                        if (value.isEmpty) {
                          refresh(() => error = l.tagCannotBeEmpty);
                          _redeemCodeShakeController.forward(from: 0);
                          return;
                        }
                        try {
                          await actions.redeemCode(ctx, value);
                          await general.refreshData();
                          if (ctx.mounted &&
                              ModalRoute.of(ctx)?.isCurrent == true) {
                            Navigator.pop(ctx);
                          }
                        } catch (e) {
                          if (!ctx.mounted) return;
                          refresh(() => error = e.toString());
                          _redeemCodeShakeController.forward(from: 0);
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showWebView(BuildContext context, String title, String url) {
    showAppWebViewModal(context, title, url);
  }

  /// Builds a styled button for a setting item.
  Widget _buildSettingsButton(
    BuildContext context, {
    required String text,
    required Widget icon,
    required VoidCallback onPressed,
    required SettingsRowPosition position,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final scale = (screenWidth / 375).clamp(0.85, 1.25);
    return SettingsGroupedRow(
      position: position,
      scale: scale,
      onTap: () {
        CortexHaptics.lightImpact();
        onPressed();
      },
      child: Row(
        children: [
          icon,
          SizedBox(width: screenWidth * 0.04),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.primaryColor.inverted,
                fontSize: screenWidth * 0.04,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          VertexIcon(
            Icons.arrow_forward_ios,
            color: AppColors.primaryColor.inverted,
            size: CortexDesign.iconSize(screenWidth, tier: 1),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    context.watch<ThemeProvider>();
    final appLocalizations = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.of(context).size.width;
    final List<Map<String, dynamic>> settingsButtons = [
      {
        'key': 'help',
        'icon': Icons.help,
        'action': () => _launchURL(context, "https://discord.gg/sK53fypPBZ"),
      },
      {
        'key': 'shareApp',
        'icon': 'assets/icons/world.svg',
        'action': () => InviteService().createAndShareReferralLink(context),
      },
      {
        'key': 'ourStory',
        'icon': 'assets/cortex.svg',
        'action': () {
          showCortexSheet<void>(context:context,isScrollControlled:true,useSafeArea:true,
              showDragHandle:true,builder:(ctx)=>SizedBox(height:MediaQuery.sizeOf(ctx).height*.84,
                child:const OnboardingScreen(isStoryMode:true)));
        },
      },
      {
        'key': 'rateUs',
        'icon': 'assets/icons/on/star.svg',
        'action': () => _launchURL(
          context,
          "https://play.google.com/store/apps/details?id=com.vertex.cortex",
        ),
      },
      {
        'key': 'redeemCode',
        'icon': Icons.redeem,
        'action': () => _showRedeemCodeDialog(context),
      },
      {
        'key': 'termsOfService',
        'icon': Icons.article,
        'action': () => _showWebView(
          context,
          appLocalizations.termsOfService,
          "https://vertexishere.com/cortex-terms-of-service",
        ),
      },
      {
        'key': 'privacyPolicy',
        'icon': Icons.privacy_tip,
        'action': () => _showWebView(
          context,
          appLocalizations.privacyPolicy,
          "https://vertexishere.com/cortex-privacy-policy",
        ),
      },
      {
        'key': 'copyrights',
        'icon': 'assets/icons/copyrights.svg',
        'action': () => _showWebView(
          context,
          appLocalizations.copyrights,
          "https://vertexishere.com/cortex-attributions",
        ),
      },
    ];

    String getLocalizedText(String key) {
      switch (key) {
        case 'help':
          return appLocalizations.help;
        case 'shareApp':
          return appLocalizations.shareApp;
        case 'ourStory':
          return appLocalizations.ourStory;
        case 'rateUs':
          return appLocalizations.rateUs;
        case 'redeemCode':
          return appLocalizations.supportCreator;
        case 'termsOfService':
          return appLocalizations.termsOfService;
        case 'privacyPolicy':
          return appLocalizations.privacyPolicy;
        case 'copyrights':
          return appLocalizations.copyrights;
        default:
          return '';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsGroupedColumn(
          scale: (screenWidth / 375).clamp(0.85, 1.25),
          children: List.generate(settingsButtons.length, (index) {
            final item = settingsButtons[index];
            final key = item['key'] as String;
            final position = index == 0
                ? SettingsRowPosition.first
                : index == settingsButtons.length - 1
                ? SettingsRowPosition.last
                : SettingsRowPosition.middle;

            if (key == 'shareApp') {
              return SettingsGroupedRow(
                position: position,
                scale: (screenWidth / 375).clamp(0.85, 1.25),
                verticalPadding: 0,
                horizontalPadding: 0,
                child: SizedBox(
                  width: double.infinity,
                  child: _PremiumButton(
                    text: getLocalizedText(key),
                    iconPath: item['icon'],
                    horizontalPadding:
                        16 * (screenWidth / 375).clamp(0.85, 1.25),
                    hasBorder: false,
                    borderRadius: 0,
                    onPressed: item['action'],
                  ),
                ),
              );
            }

            final iconData = item['icon'];
            Widget iconWidget;
            if (iconData is IconData) {
              iconWidget = VertexIcon(
                iconData,
                color: AppColors.primaryColor.inverted,
                size: CortexDesign.iconSize(screenWidth, tier: 2),
              );
            } else if (iconData is String && iconData.endsWith('.svg')) {
              iconWidget = SvgPicture.asset(
                height: CortexDesign.iconSize(screenWidth, tier: 2),
                iconData,
                width: CortexDesign.iconSize(screenWidth, tier: 2),
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor.inverted,
                  BlendMode.srcIn,
                ),
              );
            } else {
              iconWidget = const SizedBox.shrink();
            }

            return _buildSettingsButton(
              context,
              text: getLocalizedText(item['key']),
              icon: iconWidget,
              onPressed: item['action'],
              position: position,
            );
          }),
        ),
      ],
    );
  }
}

class _PremiumButton extends StatefulWidget {
  final String text;
  final String iconPath;
  final bool hasBorder;
  final double borderRadius;
  final double? horizontalPadding;
  final VoidCallback onPressed;

  const _PremiumButton({
    required this.text,
    required this.onPressed,
    this.iconPath = 'assets/icons/sparkle.svg',
    this.hasBorder = true,
    this.borderRadius = 10.0,
    this.horizontalPadding,
  });

  @override
  State<_PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<_PremiumButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;
  late final Animation<double> _shineAnimation;

  @override
  void initState() {
    super.initState();
    // 1 second active animation duration
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    // Sweep from left (-1.5) to right (1.5)
    _shineAnimation = Tween<double>(begin: -1.5, end: 1.5).animate(
      CurvedAnimation(parent: _shineController, curve: Curves.easeInOut),
    );

    // Loop logic: Play -> Wait 1s -> Play again
    _shineController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            _shineController.forward(from: 0.0);
          }
        });
      }
    });

    // Initial start delay
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) _shineController.forward();
    });
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    // If not animating for some reason (and not completed waiting), force start
    if (!_shineController.isAnimating &&
        _shineController.status != AnimationStatus.completed) {
      _shineController.forward();
    }

    final screenWidth = MediaQuery.of(context).size.width;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashFactory: InkRipple.splashFactory,
        splashColor: AppColors.primaryColor.inverted.withValues(alpha: .24),
        highlightColor: AppColors.primaryColor.inverted.withValues(alpha: .10),
        onTap: () {
          CortexHaptics.lightImpact();
          widget.onPressed();
        },
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Stack(
          children: [
            // Paint on the material so the ripple stays above the tint.
            Ink(
              padding: EdgeInsets.symmetric(
                horizontal: widget.horizontalPadding ?? screenWidth * 0.04,
                vertical: screenWidth * 0.03,
              ),
              decoration: BoxDecoration(
                // Unified background color
                color: AppColors.premium.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(widget.borderRadius),
                // Unified border
                border: widget.hasBorder
                    ? Border.all(color: AppColors.premium, width: 1)
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      SvgPicture.asset(
                        height: CortexDesign.icon,
                        widget.iconPath,
                        width: CortexDesign.icon,
                        colorFilter: ColorFilter.mode(
                          AppColors.premium,
                          BlendMode.srcIn,
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.04),
                      Text(
                        widget.text,
                        style: TextStyle(
                          color: AppColors.premium, // Premium Gold Text
                          fontSize: screenWidth * 0.041,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  VertexIcon(
                    Icons.arrow_forward_ios,
                    color: AppColors.premium,
                    size: CortexDesign.icon,
                  ),
                ],
              ),
            ),

            // 2. SHINE OVERLAY
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                child: AnimatedBuilder(
                  animation: _shineAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(screenWidth * _shineAnimation.value, 0.0),
                      child: child,
                    );
                  },
                  child: Container(
                    width: screenWidth * 0.4, // Width of the light beam
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.4),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                        stops: const [0.1, 0.5, 0.9],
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
