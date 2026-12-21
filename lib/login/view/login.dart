import 'package:cortex/settings/preferences.dart';
import 'fields.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import '../../shake.dart';

class LoginForm extends StatefulWidget {
  final Future<void> Function(String email, String password, bool rememberMe)
      onSubmit;
  final VoidCallback onForgotPassword;
  final VoidCallback onInputChanged;
  final bool isLoading;
  final String? emailError;
  final String? passwordError;
  final AnimationController emailShakeController;
  final AnimationController passwordShakeController;
  final String? initialEmail;
  const LoginForm({
    super.key,
    required this.onSubmit,
    required this.onForgotPassword,
    required this.onInputChanged,
    required this.isLoading,
    this.emailError,
    this.passwordError,
    required this.emailShakeController,
    required this.passwordShakeController,
    this.initialEmail,
  });

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _problem;
  bool _remember = false;

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail ?? '';
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _changed() {
    if (_problem != null) setState(() => _problem = null);
    widget.onInputChanged();
  }

  void _submit() {
    if (widget.isLoading) return;
    FocusScope.of(context).unfocus();
    final l = AppLocalizations.of(context)!;
    final email = _email.text.trim();
    final password = _password.text;
    String? error;
    if (!EmailValidator.validate(email)) error ??= l.invalidEmail;
    if (password.length < 6) error ??= l.invalidPassword;
    if (error != null) {
      setState(() => _problem = error);
      return;
    }
    CortexHaptics.lightImpact();
    widget.onSubmit(email, password.trim(), _remember);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final disabled = widget.isLoading;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        children: [
          AccountHeading(l.loginToYourAccount, l.loginSubtitle),
          ShakeWidget(
            controller: widget.emailShakeController,
            child: AccountField(
              controller: _email,
              kind: AccountFieldKind.email,
              label: l.email,
              enabled: !widget.isLoading,
              changed: _changed,
              maxLength: 42,
            ),
          ),
          const SizedBox(height: 10),
          ShakeWidget(
            controller: widget.passwordShakeController,
            child: AccountField(
              controller: _password,
              kind: AccountFieldKind.password,
              label: l.password,
              enabled: !widget.isLoading,
              changed: _changed,
              submit: _submit,
              maxLength: 64,
            ),
          ),
          AccountError(_problem ?? widget.emailError ?? widget.passwordError),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Checkbox(
                value: _remember,
                onChanged: disabled ? null : (value) => setState(() => _remember = value ?? false),
              ),
              Text(l.rememberMe),
              TextButton(onPressed: widget.onForgotPassword, child: Text(l.forgotPassword)),
            ],
          ),
          AccountSubmit(l.logIn, disabled ? null : _submit),
        ],
      ),
    );
  }
}
