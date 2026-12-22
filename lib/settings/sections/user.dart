import 'package:cortex/login/view/fields.dart' show AccountError;
import 'package:cortex/counted_field.dart';
import 'package:cortex/settings/widgets/account_field.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../design.dart';
import '../../sheet.dart';
import 'account.dart';
import '../../notifications/preferences.dart';
import '../../notifications/extrovert/service.dart';
import '../widgets/panel.dart';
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

/// A stateless widget that displays user management options and launches the corresponding dialogs.
class UserSection extends StatelessWidget {
  const UserSection({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    final l = AppLocalizations.of(context)!;
    final password = context.select(
      (AuthService auth) => auth.hasPasswordProvider(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _MyPlanButton(),
        const SizedBox(height: 14),
        SettingGroup([
          SettingRow(
            l.profile,
            () => showPreferencePanel<void>(
              context,
              l.profile,
              (_) => const AccountPanel(),
            ),
            icon: Icons.person_outline_rounded,
          ),
          SettingRow(
            l.username,
            () => showPreferencePanel<void>(
              context,
              l.editProfile,
              (_) => const _EditProfileDialog(),
            ),
            icon: Icons.alternate_email,
          ),
          SettingRow(l.noticePrefs, () {
            final service = context.read<ExtrovertNotificationService>();
            showPreferencePanel<void>(
              context,
              l.noticePrefs,
              (_) => NoticePanel(service),
            );
          }, icon: Icons.notifications_outlined),
          if (password)
            SettingRow(
              l.changePassword,
              () => showPreferencePanel<void>(
                context,
                l.changePassword,
                (_) => const _ChangePasswordDialog(),
              ),
              icon: Icons.lock_outline_rounded,
            ),
          SettingRow(
            l.logout,
            () => showPreferencePanel<void>(
              context,
              l.logout,
              (_) => const _LogoutDialog(),
            ),
            icon: Icons.logout_rounded,
          ),
        ]),
      ],
    );
  }
}


/// Account security summary: e-mail verification state and password change.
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
                  ? () => showPreferencePanel<void>(
                        context,
                        l10n.changePassword,
                        (_) => const _ChangePasswordDialog(),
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
