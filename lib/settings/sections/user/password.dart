part of '../user.dart';

/// A self-contained, stateful widget for the "Change Password" dialog.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog(this.uid);
  final String uid;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog>
    with TickerProviderStateMixin {
  late final AnimationController _oldPassShake,
      _newPassShake,
      _confirmPassShake;
  late final TextEditingController _oldPassController,
      _newPassController,
      _confirmPassController;

  String? _oldPassError;
  String? _newPassError;
  String? _confirmPassError;

  @override
  void initState() {
    super.initState();
    const shakeDuration = Duration(milliseconds: 500);
    _oldPassShake = AnimationController(vsync: this, duration: shakeDuration);
    _newPassShake = AnimationController(vsync: this, duration: shakeDuration);
    _confirmPassShake = AnimationController(
      vsync: this,
      duration: shakeDuration,
    );
    _oldPassController = TextEditingController();
    _newPassController = TextEditingController();
    _confirmPassController = TextEditingController();
  }

  @override
  void dispose() {
    _oldPassShake.dispose();
    _newPassShake.dispose();
    _confirmPassShake.dispose();
    _oldPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _handleChangePassword() async {
    final actionProvider = context.read<SettingsActionProvider>();
    final appLocalizations = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);

    if (context.read<AuthService>().currentUser?.uid != widget.uid) {
      setState(() => _oldPassError = appLocalizations.verifyAgain);
      return;
    }
    final oldPass = _oldPassController.text;
    final newPass = _newPassController.text;
    final confirmPass = _confirmPassController.text;

    setState(() {
      _oldPassError = null;
      _newPassError = null;
      _confirmPassError = null;
    });

    if (oldPass.isEmpty) {
      setState(() => _oldPassError = appLocalizations.passwordRequired);
      _oldPassShake.forward(from: 0);
      return;
    }
    if (newPass.length < 6) {
      setState(() => _newPassError = appLocalizations.weakPassword);
      _newPassShake.forward(from: 0);
      return;
    }
    if (newPass != confirmPass) {
      setState(() => _confirmPassError = appLocalizations.passwordsDoNotMatch);
      _confirmPassShake.forward(from: 0);
      return;
    }

    try {
      await actionProvider.changePassword(
        context,
        oldPassword: oldPass,
        newPassword: newPass,
      );
      if (mounted) {
        navigator.pop(); // Pop the dialog
        navigator.pop(); // Pop the SettingsScreen
      }
    } catch (e) {
      if (mounted) {
        setState(() => _oldPassError = e.toString());
        _oldPassShake.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final busy = context.watch<SettingsActionProvider>().isChangingPassword;
    Widget password(
      TextEditingController controller,
      AnimationController shake,
      String label,
      String? error,
    ) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ShakeWidget(
        controller: shake,
        child: Column(
          children: [
            AccountField(
              controller: controller,
              kind: AccountFieldKind.password,
              enabled: !busy,
              label: label,
              registering: controller != _oldPassController,
              error: error,
              changed: () => setState(() {
                if (controller == _oldPassController) _oldPassError = null;
                if (controller == _newPassController) _newPassError = null;
                _confirmPassError = null;
              }),
              submit: controller == _confirmPassController && !busy
                  ? _handleChangePassword
                  : null,
            ),
            AccountError(error),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        password(
          _oldPassController,
          _oldPassShake,
          l.oldPassword,
          _oldPassError,
        ),
        password(
          _newPassController,
          _newPassShake,
          l.newPassword,
          _newPassError,
        ),
        password(
          _confirmPassController,
          _confirmPassShake,
          l.confirmPassword,
          _confirmPassError,
        ),
        SheetBusy(busy),
        PanelButton(l.save, busy ? null : _handleChangePassword),
      ],
    );
  }
}
