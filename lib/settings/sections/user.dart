import 'package:cortex/counted_field.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grouped_button.dart';
import '../../notifications/introvert.dart';
import '../../sheet.dart';
import 'account.dart';
import '../../security/screen.dart' show openSecurity;
import '../../security/lock.dart' show securityText;
import '../../notifications/preferences.dart';
import '../../notifications/extrovert/service.dart';
import '../widgets/panel.dart';
import '../../l10n/app_localizations.dart';
import '../../shake.dart';
import '../../theme.dart';
import '../providers/general.dart';
import '../providers/actions.dart';
import '../services/auth.dart';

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

/// Only show actions backed by this device or the current sign-in method.
class SecuritySection extends StatelessWidget {
  final bool showTitle;
  const SecuritySection({super.key, this.showTitle = true});

  @override
  Widget build(BuildContext context) {
    final general = context.watch<SettingsGeneralProvider>();
    final auth = context.read<AuthService>();
    final l = AppLocalizations.of(context)!;
    final uid = auth.currentUser?.uid;
    void online(String title, WidgetBuilder builder) {
      if (!general.hasInternet || uid == null || auth.currentUser?.uid != uid) {
        IntrovertNotificationService.show(
          context,
          general.hasInternet ? l.verifyAgain : l.noInternetConnection,
          type: NotificationType.error,
        );
        return;
      }
      showPreferencePanel<void>(context, title, builder);
    }

    return SecurityRows(
      showTitle: showTitle,
      signedIn: !general.isAnonymous && uid != null,
      address: auth.currentUser?.email,
      verified: general.isVerified,
      password: auth.hasPasswordProvider(),
      email: () => online(l.profile, (_) => const AccountPanel()),
      change: () =>
          online(l.changePassword, (_) => _ChangePasswordDialog(uid!)),
    );
  }
}

class SecurityRows extends StatelessWidget {
  const SecurityRows({
    super.key,
    this.showTitle = true,
    required this.signedIn,
    this.address,
    required this.verified,
    required this.password,
    required this.email,
    required this.change,
  });
  final String? address;
  final bool showTitle, signedIn, verified, password;
  final VoidCallback email, change;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        if (showTitle) SettingLabel(l.security),
        SettingGroup([
          if (showTitle)
            SettingRow(
              securityText(context, 'Giriş ve cihaz güvenliği', 'Sign-in and device security'),
              () => openSecurity(context),
              icon: Icons.shield_outlined,
            ),
          if (signedIn)
            SettingRow(
              address ?? l.email,
              email,
              icon: Icons.alternate_email,
              verified: verified,
              value: verified ? null : l.unverifiedAccountHeader,
            ),
          if (signedIn && password)
            SettingRow(
              l.changePassword,
              change,
              icon: Icons.lock_outline_rounded,
            ),
          SettingRow(
            l.prefPrivacy,
            () =>
                openPreferences(context, PreferencePage.privacy, l.prefPrivacy),
            icon: Icons.privacy_tip,
          ),
        ]),
      ],
    );
  }
}
