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
  final _issues = <String, String>{};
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
    if (_issues.isNotEmpty) setState(_issues.clear);
    widget.onInputChanged();
  }

  void _submit() {
    if (widget.isLoading) return;
    FocusScope.of(context).unfocus();
    final l = AppLocalizations.of(context)!;
    final email = _email.text.trim();
    final password = _password.text;
    final issues = <String, String>{};
    if (!EmailValidator.validate(email)) issues['email'] = l.invalidEmail;
    if (password.length < 6) issues['password'] = l.invalidPassword;
    if (issues.isNotEmpty) {
      setState(() {
        _issues
          ..clear()
          ..addAll(issues);
      });
      return;
    }
    CortexHaptics.lightImpact();
    widget.onSubmit(email, password, _remember);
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
              error: _issues['email'] ?? widget.emailError,
              label: l.email,
              enabled: !widget.isLoading,
              changed: _changed,
              maxLength: 42,
            ),
          ),
          AccountError(_issues['email'] ?? widget.emailError),
          const SizedBox(height: 10),
          ShakeWidget(
            controller: widget.passwordShakeController,
            child: AccountField(
              controller: _password,
              kind: AccountFieldKind.password,
              error: _issues['password'] ?? widget.passwordError,
              label: l.password,
              enabled: !widget.isLoading,
              changed: _changed,
              submit: _submit,
              maxLength: 64,
            ),
          ),
          AccountError(_issues['password'] ?? widget.passwordError),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Checkbox(
                activeColor: Theme.of(context).colorScheme.onSurface,
                checkColor: Theme.of(context).colorScheme.surface,
                value: _remember,
                onChanged: disabled
                    ? null
                    : (value) => setState(() => _remember = value ?? false),
              ),
              Text(l.rememberMe),
              TextButton(
                onPressed: widget.onForgotPassword,
                child: Text(l.forgotPassword),
              ),
            ],
          ),
          AccountSubmit(l.logIn, disabled ? null : _submit),
        ],
      ),
    );
  }
}
