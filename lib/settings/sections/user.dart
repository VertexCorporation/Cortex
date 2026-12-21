import 'package:cortex/settings/preferences.dart';
import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
            icon: Icons.person_outline_rounded,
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
