import '../notifications/introvert.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/widgets/panel.dart';
import '../sheet.dart';
import 'lock.dart';

Future<void> recoverAuthenticator(BuildContext context) async {
  String t(String tr, String en) => securityText(context, tr, en);
  var email = '', code = '', confirmation = '';
  final pattern = RegExp(r'^[a-fA-F0-9]{32}$');
  Widget proofField(String label, ValueChanged<String> changed) => TextField(
    autocorrect: false,
    enableSuggestions: false,
    obscureText: true,
    enableIMEPersonalizedLearning: false,
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp('[a-fA-F0-9]')),
      LengthLimitingTextInputFormatter(32),
    ],
    decoration: panelFieldDecoration(context).copyWith(labelText: label),
    onChanged: changed,
  );
  final api = FirebaseFunctions.instanceFor(region: 'europe-west1')
      .httpsCallable('cortexRecovery');
  final go = await showPreferencePanel<bool>(
    context,
    t('Hesabını kurtar', 'Recover account'),
    (sheet) => StatefulBuilder(
      builder: (ctx, refresh) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(
              'Kayıtlı kurtarma kodunu kullan. E-posta onayından sonra doğrulayıcın ve geçiş anahtarların kaldırılır, tüm oturumların kapatılır.',
              'Use a saved recovery code. Email confirmation removes your authenticator and passkeys and ends all sessions.',
            ),
          ),
          TextField(
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.emailAddress,
            decoration: panelFieldDecoration(context).copyWith(
              labelText: t('Hesap e-postası', 'Account email'),
            ),
            onChanged: (v) => refresh(() => email = v.trim()),
          ),
          proofField(
            t('Kurtarma kodu', 'Recovery code'),
            (v) => refresh(() => code = v),
          ),
          PanelButton(
            t('Onay kodu iste', 'Request confirmation'),
            email.contains('@') && pattern.hasMatch(code)
                ? () => Navigator.pop(sheet, true)
                : null,
          ),
        ],
      ),
    ),
  );
  if (go != true || !context.mounted) return;
  try {
    final start = await api.call({
      'action': 'start',
      'email': email,
      'code': code,
    });
    if (!context.mounted) return;
    final yes = await showPreferencePanel<bool>(
      context,
      t('E-postanı kontrol et', 'Check your email'),
      (sheet) => StatefulBuilder(
        builder: (ctx, refresh) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(
                'Bilgilerin doğruysa e-postana gelen kodu 10 dakika içinde gir. Bu kodu kimseyle paylaşma.',
                'If your details match, enter the emailed code within 10 minutes. Never share this code.',
              ),
            ),
            proofField(
              t('E-posta onay kodu', 'Email confirmation code'),
              (v) => refresh(() => confirmation = v),
            ),
            PanelButton(
              t('Doğrulayıcıyı kaldır', 'Remove authenticator'),
              pattern.hasMatch(confirmation)
                  ? () => Navigator.pop(sheet, true)
                  : null,
              danger: true,
            ),
          ],
        ),
      ),
    );
    if (yes != true || !context.mounted) return;
    await api.call({
      'action': 'finish',
      'email': email,
      'code': code,
      'ticket': start.data['ticket'],
      'confirmation': confirmation,
    });
    if (!context.mounted) return;
    await showPreferencePanel<void>(
      context,
      t('Tekrar giriş yap', 'Sign in again'),
      (ctx) => Column(
        children: [
          Text(
            t(
              'Eski oturumların kapatıldı. Normal şekilde giriş yapıp Güvenlik bölümünden yeni doğrulayıcı ekle.',
              'Your sessions have ended. Sign in normally and add a new authenticator in Security.',
            ),
          ),
          PanelButton(t('Tamam', 'OK'), () => Navigator.pop(ctx)),
        ],
      ),
    );
  } catch (_) {
    if (context.mounted) {
      IntrovertNotificationService.show(
        context,
        t('Kurtarma tamamlanamadı. Bilgilerini kontrol edip tekrar dene.',
            'Recovery failed. Check your details and try again.'),
        type: NotificationType.error,
      );
    }
  }
}
