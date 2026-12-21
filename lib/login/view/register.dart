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
  String? _problem;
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
    if (_problem != null) setState(() => _problem = null);
    widget.onInputChanged();
  }

  void _submit() {
    if (widget.isLoading || !widget.agreeToTerms) return;
    FocusScope.of(context).unfocus();
    final l = AppLocalizations.of(context)!;
    final email = _email.text.trim();
    final password = _password.text;
    String? error;
    final username = _username.text.trim();
    if (username.length < 3) {
      error = l.usernameTooShort;
    } else if (username.length > 20) {
      error = l.usernameTooLong;
    } else if (!_validUsername.hasMatch(username)) {
      error = l.invalidUsernameCharacters;
    }
    if (!EmailValidator.validate(email)) error ??= l.invalidEmail;
    if (password.length < 6) error ??= l.invalidPassword;
    if (error != null) {
      setState(() => _problem = error);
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
              label: l.username,
              enabled: !widget.isLoading,
              changed: _changed,
              registering: true,
              maxLength: 20,
            ),
          ),
          const SizedBox(height: 10),
          ShakeWidget(
            controller: widget.emailShakeController,
            child: AccountField(
              controller: _email,
              kind: AccountFieldKind.email,
              label: l.email,
              enabled: !widget.isLoading,
              changed: () {
                widget.emailChanged?.call(_email.text);
                _changed();
              },
              registering: true,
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
              registering: true,
              submit: _submit,
              maxLength: 64,
            ),
          ),
          AccountError(
            _problem ?? widget.usernameError ?? widget.emailError ?? widget.passwordError,
          ),
          const SizedBox(height: 14),
          AccountSubmit(l.signUp, disabled ? null : _submit),
        ],
      ),
    );
  }
}
