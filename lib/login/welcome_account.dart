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
    // Freeze the active copy during this presentation. No startup fetch.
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
    final busy = _auth.isLoading;
    final gap =
        ((MediaQuery.sizeOf(context).height -
                    MediaQuery.paddingOf(context).vertical -
                    MediaQuery.viewInsetsOf(context).bottom -
                    755) /
                9)
            .clamp(0.0, 12.0);
    final login = _auth.authMode == AuthMode.login;
    final socialEnabled = !busy && (login || _auth.agreeToTerms);
    Widget social(Widget icon, String text, VoidCallback action) => SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff242426),
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onPressed: socialEnabled
            ? () {
                FocusScope.of(context).unfocus();
                action();
              }
            : null,
        icon: icon,
        label: Text(text, textAlign: TextAlign.center),
      ),
    );
    return Theme(
      data: ThemeData.dark(useMaterial3: true).copyWith(
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
      ),
      child: Welcome(
        motion: _motion,
        intro: _intro,
        invitation: _invite,
        busy: busy,
        form: Column(
          children: [
            SizedBox(height: gap),
            if (login) ...[
              Text(
                l.welcomeHeading,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l.welcomeAccount,
                style: const TextStyle(color: Colors.white60, fontSize: 15),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 17 + gap * .55),
              WelcomeFields(
                initialEmail: widget.email,
                motion: _motion,
                emailLabel: l.email,
                passwordLabel: l.password,
                forgot: tr ? 'Şifremi unuttum' : l.forgotPassword,
                login: tr ? 'Giriş yap' : l.logIn,
                invalidEmail: l.invalidEmail,
                emptyPassword: l.passwordRequired,
                busy: busy,
                error: _auth.loginEmailError,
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
                usernameShakeController: _auth.registerUsernameShakeController,
                emailShakeController: _auth.registerEmailShakeController,
                passwordShakeController: _auth.registerPasswordShakeController,
                fontScale: 1,
                onInputChanged: _auth.clearErrorsOnInput,
                onSubmit: (u, e, p) =>
                    FirebaseAuth.instance.currentUser?.isAnonymous == true
                    ? _auth.submitUpgrade(context, u, e, p)
                    : _auth.submitRegister(context, u, e, p),
              ),
              Row(
                children: [
                  Checkbox(
                    value: _auth.agreeToTerms,
                    onChanged: busy ? null : (_) => _auth.toggleAgreeToTerms(),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () => _auth.showTermsAndPolicy(context),
                      child: Text(l.iHaveReadAndAgree),
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(
              height: 2,
              child: busy
                  ? const LinearProgressIndicator(
                      color: Colors.white70,
                      backgroundColor: Colors.transparent,
                    )
                  : null,
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 11 + gap * .6),
              child: Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      l.or,
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
            ),
            social(
              SvgPicture.asset(
                'assets/icons/google.svg',
                width: 20,
                height: 20,
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
              ),
              tr ? 'Google ile devam et' : l.continueWithGoogle,
              () => _auth.signInWithGoogle(context),
            ),
            SizedBox(height: 7 + gap * .35),
            social(
              const Icon(Icons.apple, size: 23),
              tr ? 'Apple ile devam et' : l.continueWithApple,
              () => _auth.signInWithApple(context),
            ),
            SizedBox(height: gap),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.center,
              children: [
                Text(
                  login ? l.dontHaveAccount : l.alreadyHaveAccount,
                  style: const TextStyle(color: Colors.white60),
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
            if (login)
              TextButton(
                onPressed: busy
                    ? null
                    : () => _auth.showTermsAndPolicy(context),
                child: Text(
                  l.welcomeLegal,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
