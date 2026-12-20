part of '../user.dart';

class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final actions = context.watch<SettingsActionProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.logoutConfirmationTitle),
        PanelButton(
          l.logout,
          actions.isLoggingOut ? null : () => actions.performLogout(context),
          danger: true,
        ),
        TextButton(
          onPressed: actions.isLoggingOut ? null : () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
