import 'package:cortex/settings/preferences.dart' show CortexHaptics;
import 'package:cortex/counted_field.dart';
import 'package:cortex/login/view/fields.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, User;
import 'package:cortex/funds/backend.dart';
import 'package:cortex/funds/funds.dart';
import 'package:cortex/navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grouped_button.dart';
import '../../notifications/introvert.dart';
import '../../sheet.dart';
import 'account.dart';
import '../../security/screen.dart' show SecurityPanel;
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

class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key, this.auth});
  final FirebaseAuth? auth;

  void _open(BuildContext context) {
    final source = auth ?? FirebaseAuth.instance;
    final changes = source.authStateChanges();
    showPreferencePanel<void>(
      context,
      AppLocalizations.of(context)!.security,
      (_) => StreamBuilder<User?>(
        stream: changes,
        initialData: source.currentUser,
        builder: (_, snap) => SecurityPanel(
          key: ValueKey(snap.data?.uid),
          account: snap.data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        SettingLabel(l.security),
        SettingGroup([
          SettingRow(
            securityText(
              context,
              'Giriş ve cihaz güvenliği',
              'Sign-in and device security',
            ),
            () => _open(context),
            icon: Icons.shield_outlined,
          ),
        ]),
      ],
    );
  }
}

class PasswordSection extends StatelessWidget {
  const PasswordSection({super.key});

  @override
  Widget build(BuildContext context) {
    final general = context.watch<SettingsGeneralProvider>();
    final auth = context.read<AuthService>();
    final uid = auth.currentUser?.uid;
    if (general.isAnonymous || uid == null || !auth.hasPasswordProvider()) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context)!;
    void change() {
      if (!general.hasInternet || auth.currentUser?.uid != uid) {
        IntrovertNotificationService.show(
          context,
          general.hasInternet ? l.verifyAgain : l.noInternetConnection,
          type: NotificationType.error,
        );
        return;
      }
      showPreferencePanel<void>(
        context,
        l.changePassword,
        (_) => _ChangePasswordDialog(uid),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: SettingGroup([
        SettingRow(l.changePassword, change, icon: Icons.lock_outline_rounded),
      ]),
    );
  }
}
