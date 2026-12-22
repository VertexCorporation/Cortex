import 'package:cortex/settings/preferences.dart';

import 'fields.dart';

import 'package:cortex/l10n/app_localizations.dart';
import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';

import '../../shake.dart';

class RegisterForm extends StatefulWidget {
  final Future<void> Function(String username, String email, String password)
  onSubmit;
  final VoidCallback onInputChanged;
  final bool isLoading;
  final bool agreeToTerms;
  final String? usernameError;
  final String? emailError;
  final String? passwordError;
  final AnimationController usernameShakeController;
  final AnimationController emailShakeController;
  final AnimationController passwordShakeController;
  final String? initialEmail;
  final ValueChanged<String>? emailChanged;

  const RegisterForm({
    super.key,
    required this.onSubmit,
    required this.onInputChanged,
    required this.isLoading,
    required this.agreeToTerms,
    this.usernameError,
    this.emailError,
    this.passwordError,
    required this.usernameShakeController,
    required this.emailShakeController,
    required this.passwordShakeController,
    this.initialEmail,
    this.emailChanged,
  });

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _issues = <String, String>{};
  final _username = TextEditingController();
  static final _validUsername = RegExp(
    r'^[a-z0-9çğıöşü._-]{3,20}$',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail ?? '';
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  void _changed() {
    if (_issues.isNotEmpty) setState(_issues.clear);
    widget.onInputChanged();
  }

  void _submit() {
    if (widget.isLoading || !widget.agreeToTerms) return;
    FocusScope.of(context).unfocus();
    final l = AppLocalizations.of(context)!;
    final email = _email.text.trim();
    final password = _password.text;
    final issues = <String, String>{};
    final username = _username.text.trim();
    if (username.length < 3) {
      issues['username'] = l.usernameTooShort;
    } else if (username.length > 20) {
      issues['username'] = l.usernameTooLong;
    } else if (!_validUsername.hasMatch(username)) {
      issues['username'] = l.invalidUsernameCharacters;
    }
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
    widget.onSubmit(username.toLowerCase(), email, password.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final disabled = widget.isLoading || !widget.agreeToTerms;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Column(
        children: [
          AccountHeading(l.createYourAccount, l.registerSubtitle),
          ShakeWidget(
            controller: widget.usernameShakeController,
            child: AccountField(
              controller: _username,
              kind: AccountFieldKind.username,
              error: _issues['username'] ?? widget.usernameError,
              label: l.username,
              enabled: !widget.isLoading,
              changed: _changed,
              registering: true,
              maxLength: 20,
            ),
          ),
          AccountError(_issues['username'] ?? widget.usernameError),
          const SizedBox(height: 10),
          ShakeWidget(
            controller: widget.emailShakeController,
            child: AccountField(
              controller: _email,
              kind: AccountFieldKind.email,
              error: _issues['email'] ?? widget.emailError,
              label: l.email,
              enabled: !widget.isLoading,
              changed: () {
                widget.emailChanged?.call(_email.text);
                _changed();
              },
              registering: true,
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
              registering: true,
              submit: _submit,
              maxLength: 64,
            ),
          ),
          AccountError(_issues['password'] ?? widget.passwordError),
          const SizedBox(height: 14),
          AccountSubmit(l.signUp, disabled ? null : _submit),
        ],
      ),
    );
  }
}
