import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../app.dart';
import '../../design.dart';
import '../../darkener.dart';
import '../../l10n/app_localizations.dart';
import '../../shake.dart';
import '../../theme.dart';
import '../providers/general.dart';
import '../providers/actions.dart';
import '../services/auth.dart';
import '../widgets/grouped_button.dart';

part 'user/edit.dart';

part 'user/password.dart';

part 'user/logout.dart';

part 'user/plan.dart';

void _showUserActionDialog(BuildContext context, {required Widget child}) {
  final RestoreCallback restoreNavBar = Darkener.darken();
  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'UserActionDialog',
    pageBuilder: (ctx, _, _) {
      final keyboardPadding = MediaQuery.of(ctx).viewInsets.bottom;
      return AnimatedPadding(
        padding: EdgeInsets.only(bottom: keyboardPadding),
        duration: const Duration(milliseconds: 50),
        curve: Curves.easeInOut,
        child: child,
      );
    },
  ).whenComplete(restoreNavBar);
}

/// A stateless widget that displays user management options and launches the corresponding dialogs.
class UserSection extends StatelessWidget {
  const UserSection({super.key});

  Widget _buildCenteredButton(BuildContext context,
      {required String text,
      required VoidCallback onPressed,
      bool enabled = true}) {
    return SettingsActionRow(
      label: text,
      enabled: enabled,
      onTap: () {
        HapticFeedback.lightImpact();
        onPressed();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final appLocalizations = AppLocalizations.of(context)!;
    final hasInternet = context.watch<SettingsGeneralProvider>().hasInternet;

    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(appLocalizations.user,
            style: TextStyle(
                color: AppColors.primaryColor.inverted,
                fontSize: screenWidth * 0.05,
                fontWeight: FontWeight.w600)),
        SizedBox(height: screenHeight * 0.01),
        Text(appLocalizations.manageProfileDescription,
            style: TextStyle(
                color: AppColors.quinaryColor, fontSize: screenWidth * 0.035)),
        SizedBox(height: screenHeight * 0.02),
        // Premium / My Plan Button
        const _MyPlanButton(),
        SizedBox(height: screenHeight * 0.015),
        _buildCenteredButton(
          context,
          text: appLocalizations.editProfile,
          enabled: hasInternet,
          onPressed: () => _showUserActionDialog(
            context,
            child: const _EditProfileDialog(),
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
        _buildCenteredButton(
          context,
          text: appLocalizations.logout,
          enabled: hasInternet,
          onPressed: () => _showUserActionDialog(
            context,
            child: const _LogoutDialog(),
          ),
        ),
        SizedBox(height: screenWidth * 0.04),
      ],
    );
  }
}

class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final SettingsGeneralProvider general =
        context.watch<SettingsGeneralProvider>();
    final bool hasInternet = general.hasInternet;
    final bool isVerified = general.isVerified;
    final bool hasPassword = context.select(
      (AuthService auth) => auth.hasPasswordProvider(),
    );
    final String? email = context.read<AuthService>().currentUser?.email;
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double scale = screenWidth / 400.0;
    final bool canChangePassword = hasInternet && hasPassword;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.security,
          style: TextStyle(
            color: AppColors.primaryColor.inverted,
            fontSize: 18 * scale,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 4 * scale),
        Text(
          l10n.securityDescription,
          style: TextStyle(
            color: AppColors.quinaryColor,
            fontSize: 13 * scale,
          ),
        ),
        SizedBox(height: 12 * scale),
        SettingsGroupedColumn(
          scale: (screenWidth / 375).clamp(0.85, 1.25),
          children: [
            SettingsGroupedRow(
              position: SettingsRowPosition.first,
              scale: (screenWidth / 375).clamp(0.85, 1.25),
              child: Row(
                children: [
                  Icon(
                    Icons.alternate_email_rounded,
                    color: AppColors.primaryColor.inverted,
                    size: CortexDesign.iconSize(screenWidth, tier: 1),
                  ),
                  SizedBox(width: 12 * scale),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.email,
                          style: TextStyle(
                            color: AppColors.primaryColor.inverted,
                            fontSize: 14 * scale,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (email != null && email.isNotEmpty)
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.quinaryColor,
                              fontSize: 12 * scale,
                            ),
                          ),
                        SizedBox(height: 5 * scale),
                        Row(
                          children: [
                            Icon(
                              isVerified
                                  ? Icons.verified_rounded
                                  : Icons.warning_amber_rounded,
                              color: isVerified
                                  ? AppColors.septenaryColor
                                  : AppColors.quinaryColor,
                              size: 15 * scale,
                            ),
                            SizedBox(width: 5 * scale),
                            Expanded(
                              child: Text(
                                isVerified
                                    ? l10n.emailVerified
                                    : l10n.unverifiedAccountHeader,
                                style: TextStyle(
                                  color: AppColors.quinaryColor,
                                  fontSize: 12 * scale,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SettingsGroupedRow(
              position: SettingsRowPosition.last,
              scale: (screenWidth / 375).clamp(0.85, 1.25),
              onTap: canChangePassword
                  ? () => _showUserActionDialog(
                        context,
                        child: const _ChangePasswordDialog(),
                      )
                  : null,
              child: Opacity(
                opacity: canChangePassword ? 1 : 0.5,
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.primaryColor.inverted,
                      size: CortexDesign.iconSize(screenWidth, tier: 1),
                    ),
                    SizedBox(width: 12 * scale),
                    Expanded(
                      child: Text(
                        l10n.changePassword,
                        style: TextStyle(
                          color: AppColors.primaryColor.inverted,
                          fontSize: 14 * scale,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: AppColors.primaryColor.inverted,
                      size: CortexDesign.iconSize(screenWidth, tier: 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
