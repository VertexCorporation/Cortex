import '../notifications/introvert.dart';
import 'recovery.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart' show navigatorKey;
import '../sheet.dart';
import '../settings/widgets/panel.dart';
import '../l10n/app_localizations.dart';
import 'lock.dart';
import 'google.dart';

Future<String?> _ask(
  BuildContext c, {
  String? secret,
  bool password = false,
  bool canRecover = false,
}) {
  String input = '';
  final l = AppLocalizations.of(c)!;
  return showPreferencePanel<String>(
    c,
    password
        ? l.password
        : securityText(c, 'Doğrulama kodu', 'Verification code'),
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (secret != null) ...[
          Text(
            securityText(
              ctx,
              'Doğrulayıcı uygulamana bu kurulum anahtarını gir. Anahtarı kimseyle paylaşma.',
              'Enter this setup key in your authenticator. Keep it private.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: SelectableText(
              secret,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
        TextField(
          autofocus: true,
          obscureText: true,
          enableIMEPersonalizedLearning: false,
          autofillHints: password ? null : const [AutofillHints.oneTimeCode],
          enableSuggestions: false,
          autocorrect: false,
          keyboardType: password
              ? TextInputType.visiblePassword
              : TextInputType.number,
          inputFormatters: password
              ? null
              : [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
          decoration: panelFieldDecoration(ctx).copyWith(
            labelText: password
                ? l.password
                : securityText(ctx, '6 haneli kod', '6-digit code'),
          ),
          onChanged: (v) => input = v,
        ),
        if (canRecover)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'recover'),
            child: Text(
              securityText(
                ctx,
                'Doğrulayıcıma erişemiyorum',
                'I lost access to my authenticator',
              ),
            ),
          ),
        PanelButton(l.confirm, () {
          if (password ? input.isNotEmpty : input.length == 6) {
            Navigator.pop(ctx, input);
          }
        }),
      ],
    ),
  );
}

Future<UserCredential> withSecondFactor(
  Future<UserCredential> Function() signIn,
) async {
  try {
    return await signIn();
  } on FirebaseAuthMultiFactorException catch (e) {
    final factors = e.resolver.hints.whereType<TotpMultiFactorInfo>().toList();
    final ctx = navigatorKey.currentState?.overlay?.context;
    if (ctx == null || !ctx.mounted || factors.isEmpty) rethrow;
    final factor = factors.length == 1
        ? factors.first
        : await showPreferencePanel<TotpMultiFactorInfo>(
            ctx,
            securityText(ctx, 'Doğrulayıcı seç', 'Choose authenticator'),
            (c) => Column(
              children: [
                for (final f in factors)
                  SettingRow(
                    f.displayName ?? securityText(c, 'Doğrulayıcı', 'Authenticator'),
                    () => Navigator.pop(c, f),
                    icon: Icons.security_rounded,
                  ),
              ],
            ),
          );
    if (factor == null || !ctx.mounted) rethrow;
    final code = await _ask(ctx, canRecover: mobileSecurity);
    if (code == 'recover') {
      if (ctx.mounted) await recoverAuthenticator(ctx);
      throw FirebaseAuthException(code: 'cancelled');
    }
    if (code == null) throw FirebaseAuthException(code: 'cancelled');
    final assertion = await TotpMultiFactorGenerator.getAssertionForSignIn(
      factor.uid,
      code,
    );
    return e.resolver.resolveSignIn(assertion);
  }
}

List<String> verificationMethods(Iterable<String> providers, {required bool hasEmail}) =>
    [for (final id in ['google.com', 'apple.com', if (hasEmail) 'password'])
      if (providers.contains(id)) id];

Future<bool> verifyIdentity(BuildContext c, {User? expected}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null ||
      user.isAnonymous ||
      expected != null && user.uid != expected.uid) {
    return false;
  }
  final methods = verificationMethods(
    user.providerData.map((p) => p.providerId),
    hasEmail: user.email != null,
  );
  try {
    final method = methods.length > 1
        ? await showPreferencePanel<String>(
            c,
            securityText(c, 'Kimliğini doğrula', 'Verify your identity'),
            (ctx) => SettingGroup([
              for (final id in methods)
                SettingRow(
                  switch (id) {
                    'google.com' => 'Google',
                    'apple.com' => 'Apple',
                    _ => AppLocalizations.of(ctx)!.password,
                  },
                  () => Navigator.pop(ctx, id),
                ),
            ]),
          )
        : methods.firstOrNull;
    if (!c.mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
      return false;
    }
    if (method == null && methods.isNotEmpty) return false;
    if (method == 'password') {
      final password = await _ask(c, password: true);
      if (password == null) return false;
      await withSecondFactor(
        () => user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: user.email!, password: password),
        ),
      );
    } else if (method == 'google.com' && mobileSecurity) {
      final credential = await requestGoogleCredential();
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return false;
      await withSecondFactor(
        () => user.reauthenticateWithCredential(credential),
      );
    } else if (method == 'apple.com' ||
        method == 'google.com') {
      await withSecondFactor(
        () => user.reauthenticateWithProvider(
          method == 'apple.com'
              ? AppleAuthProvider()
              : GoogleAuthProvider(),
        ),
      );
    } else {
      throw StateError('Unsupported provider');
    }
    await user.getIdToken(true);
    return FirebaseAuth.instance.currentUser?.uid == user.uid;
  } catch (_) {
    if (c.mounted) {
      IntrovertNotificationService.show(
        c,
        securityText(c, 'Kimliğin doğrulanamadı. Tekrar giriş yapıp dene.',
            'Verification failed. Sign in again and retry.'),
        type: NotificationType.error,
      );
    }
    return false;
  }
}

Future<bool> manageFactor(
  BuildContext c,
  User user,
  TotpMultiFactorInfo? factor,
) async {
  if (!user.emailVerified) {
    throw FirebaseAuthException(code: 'unverified-email');
  }
  if (!await verifyIdentity(c, expected: user) || !c.mounted) return false;
  if (factor != null) {
    final yes = await showPreferencePanel<bool>(
      c,
      securityText(c, 'Doğrulayıcı kaldırılsın mı?', 'Remove authenticator?'),
      (ctx) => PanelButton(
        securityText(ctx, 'Kaldır', 'Remove'),
        () => Navigator.pop(ctx, true),
        danger: true,
      ),
    );
    if (yes == true && FirebaseAuth.instance.currentUser?.uid == user.uid) {
      await user.multiFactor.unenroll(multiFactorInfo: factor);
    } else {
      return false;
    }
  } else {
    final key = await TotpMultiFactorGenerator.generateSecret(
      await user.multiFactor.getSession(),
    );
    if (!c.mounted) return false;
    final code = await _ask(c, secret: key.secretKey);
    if (code == null || FirebaseAuth.instance.currentUser?.uid != user.uid) {
      return false;
    }
    final assertion = await TotpMultiFactorGenerator.getAssertionForEnrollment(
      key,
      code,
    );
    await user.multiFactor.enroll(
      assertion,
      displayName: 'Cortex Authenticator',
    );
  }
  return FirebaseAuth.instance.currentUser?.uid == user.uid;
}
