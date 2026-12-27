import 'package:cloud_firestore/cloud_firestore.dart' hide Expression;

import '../glass.dart';
import '../theme.dart';

import 'package:cortex/brand/icon.dart';

import '../security/passkeys.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../l10n/app_localizations.dart';
import '../sheet_motion.dart';
import '../startup/face.dart';
import '../startup/welcome.dart';
import 'controller.dart';
import 'view/register.dart';
import 'view/fields.dart';

class WelcomeAccount extends StatefulWidget {
  const WelcomeAccount({super.key, this.email});
  final String? email;
  @override
  State<WelcomeAccount> createState() => _WelcomeAccountState();
}

class _WelcomeAccountState extends State<WelcomeAccount>
    with TickerProviderStateMixin {
  final _auth = LoginController();
  final _motion = WelcomeMotion();
  late WelcomeRoute _route;
  late String _intro, _invite;
  String? _locale;
  late String? _email = widget.email;

  @override
  void initState() {
    super.initState();
    _auth.initialize(this, context);
    _auth.onAuthenticated = _success;
    _auth.onRejected = () => _motion.show(Expression.surprised);
    _auth.addListener(_changed);
  }

  void _changed() {
    _route.locked = _auth.isLoading;
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context)! as WelcomeRoute;
    final l = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    if (_locale == lang) return;
    _locale = lang;
    // Use local copy immediately, including offline launches.
    String copy(String key, String fallback, int limit) {
      try {
        final value = FirebaseRemoteConfig.instance
            .getString('welcome_${key}_$lang')
            .trim();
        if (value.isNotEmpty && value.length <= limit) return value;
      } catch (_) {
        /* Remote Config is optional on offline launches. */
      }
      return fallback;
    }

    _intro = copy('intro', l.welcomeIntro, 165);
    _invite = copy('invite', l.welcomeInvite, 65);
    if (!_route.compact && (lang == 'tr' || lang == 'en')) {
      _loadCopy(lang);
    }
  }

  Future<void> _loadCopy(String lang) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .doc('publicContent/cortexWelcome')
          .get();
      if (!mounted || _locale != lang || !snapshot.exists) return;
      final data = snapshot.data()!;
      String read(String key, String fallback, int limit) {
        final value = data['${key}_$lang'];
        return value is String &&
                value.trim().isNotEmpty &&
                value.length <= limit
            ? value.trim()
            : fallback;
      }

      setState(() {
        _intro = read('intro', _intro, 165);
        _invite = read('invite', _invite, 65);
      });
    } on FirebaseException {
      // Copy updates must never block authentication.
    }
  }

  Future<void> _success() async {
    FocusScope.of(context).unfocus();
    _motion.show(Expression.happy);
    if (!_route.compact && !MediaQuery.disableAnimationsOf(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 780));
    }
    if (!mounted || !_route.isActive) return;
    if (_route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(_route);
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_changed);
    _auth.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tr = Localizations.localeOf(context).languageCode == 'tr';
    AppColors.watch(context);
    final ink = CortexGlass.ink;
    final muted = ink.withValues(alpha: .68);
    final busy = _auth.isLoading;
    final gap =
        ((MediaQuery.sizeOf(context).height -
                    MediaQuery.paddingOf(context).vertical -
                    MediaQuery.viewInsetsOf(context).bottom -
                    755) /
                9)
            .clamp(0.0, 12.0);
    final login = _auth.authMode == AuthMode.login;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final socialEnabled = !busy && (login || _auth.agreeToTerms);
    Widget social(Widget icon, String text, VoidCallback action) => SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: CortexGlass.raised,
          foregroundColor: ink,
          minimumSize: const Size(48, 49),
          shape: const StadiumBorder(),
          side: BorderSide.none,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onPressed: socialEnabled
            ? () {
                FocusScope.of(context).unfocus();
                action();
              }
            : null,
        child: ProviderLabel(icon, text),
      ),
    );
    return Theme(
      data: Theme.of(context).copyWith(
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: ink),
        ),
      ),
      child: Welcome(
        motion: _motion,
        intro: _intro,
        invitation: _invite,
        busy: busy,
        registering: !login,
        form: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.center,
            children: [
              for (final old in previous)
                Positioned(
                  left: 0,
                  right: 0,
                  child: ExcludeSemantics(child: IgnorePointer(child: old)),
                ),
              ?current,
            ],
          ),
          child: Column(
            key: ValueKey(login),
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: gap),
              if (login) ...[
                AccountHeading(l.welcomeHeading, l.welcomeAccount),
                WelcomeFields(
                  initialEmail: _email,
                  emailChanged: (email) => _email = email,
                  motion: _motion,
                  emailLabel: l.email,
                  passwordLabel: l.password,
                  forgot: tr ? 'Şifremi unuttum' : l.forgotPassword,
                  login: tr ? 'Giriş yap' : l.logIn,
                  invalidEmail: l.invalidEmail,
                  emptyPassword: l.passwordRequired,
                  busy: busy,
                  emailError: _auth.loginEmailError,
                  error: _auth.loginPasswordError,
                  submit: (email, password) =>
                      _auth.submitLogin(context, email, password, false),
                  reset: () => _auth.launchResetPasswordURL(context),
                  changed: _auth.clearErrorsOnInput,
                ),
              ] else ...[
                RegisterForm(
                  isLoading: busy,
                  agreeToTerms: _auth.agreeToTerms,
                  usernameError: _auth.registerUsernameError,
                  emailError: _auth.registerEmailError,
                  passwordError: _auth.registerPasswordError,
                  usernameShakeController:
                      _auth.registerUsernameShakeController,
                  emailShakeController: _auth.registerEmailShakeController,
                  passwordShakeController:
                      _auth.registerPasswordShakeController,
                  initialEmail: _email,
                  emailChanged: (email) => _email = email,
                  onInputChanged: _auth.clearErrorsOnInput,
                  onSubmit: (u, e, p) =>
                      FirebaseAuth.instance.currentUser?.isAnonymous == true
                      ? _auth.submitUpgrade(context, u, e, p)
                      : _auth.submitRegister(context, u, e, p),
                ),
                Row(
                  children: [
                    Checkbox(
                      activeColor: ink,
                      checkColor: AppColors.primaryColor,
                      value: _auth.agreeToTerms,
                      onChanged: busy
                          ? null
                          : (_) => _auth.toggleAgreeToTerms(),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () => _auth.showTermsAndPolicy(context),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: ConsentLabel(l.iHaveReadAndAgree),
                      ),
                    ),
                  ],
                ),
              ],
              if (!typing) ...[
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 11 + gap * .6),
                  child: Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(l.or, style: TextStyle(color: muted)),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                ),
                social(
                  SvgPicture.asset(
                    'assets/icons/google.svg',
                    width: 22,
                    height: 22,
                    colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
                  ),
                  tr ? 'Google ile devam et' : l.continueWithGoogle,
                  () => _auth.signInWithGoogle(context),
                ),
                SizedBox(height: 7 + gap * .35),
                social(
                  const Icon(Icons.apple, size: 22),
                  tr ? 'Apple ile devam et' : l.continueWithApple,
                  () => _auth.signInWithApple(context),
                ),
                if (login)
                  PasskeyEntry(
                    builder: (text) => Padding(
                      padding: EdgeInsets.only(top: 7 + gap * .35),
                      child: social(
                        const VertexIcon(Icons.key_rounded, size: 22),
                        text,
                        () => _auth.signInWithPasskey(context),
                      ),
                    ),
                  ),
              ],
              SizedBox(height: gap),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  Text(
                    login ? l.dontHaveAccount : l.alreadyHaveAccount,
                    style: TextStyle(color: muted),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            _motion.show(Expression.idle);
                            _auth.switchAuthMode();
                          },
                    child: Text(
                      login ? (tr ? 'Kayıt ol' : l.signUp) : l.logIn,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              SizedBox(height: gap),
              if (login && !typing)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => _auth.showTermsAndPolicy(context),
                  child: Text(
                    l.welcomeLegal,
                    style: TextStyle(fontSize: 11.5, color: muted),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
