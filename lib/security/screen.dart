import 'package:cloud_functions/cloud_functions.dart';
import 'package:cortex/network/app_attestation.dart';
import '../design.dart';
import '../glass.dart';
import 'package:cortex/brand/icon.dart';
import 'passkeys.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../initialization.dart';
import '../notifications/introvert.dart';
import '../l10n/app_localizations.dart';
import '../sheet.dart';
import '../theme.dart';
import '../settings/preferences.dart';

import '../settings/widgets/panel.dart';
import 'api_keys.dart';
import 'lock.dart';
import 'identity.dart';
import 'devices.dart';


part 'screen/sessions.dart';

enum SecurityPage { device, factors, sessions, apiKeys }

class SecurityPanel extends StatefulWidget {
  const SecurityPanel({super.key, required this.account, this.page = SecurityPage.device});
  final SecurityPage page;
  final User? account;

  @override
  State<SecurityPanel> createState() => _SecurityState();
}

class _SecurityState extends State<SecurityPanel> {
  User? get account => widget.account;
  final lock = DeviceLock.instance;
  String? sessionFailure;
  bool busy = false, unavailable = false, loading = true;
  Map? data;
  List<Map>? apiKeys;
  String? apiKeyError;
  bool? passkeysSupported;
  List<Map>? passkeys;
  List<int> failed = [];
  List<TotpMultiFactorInfo>? factors;
  String t(String tr, String en) => securityText(context, tr, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final user = account;
    final page = widget.page;
    if (user == null || user.isAnonymous || page == SecurityPage.device) {
      loading = false;
      return;
    }
    if (!mobileSecurity && page != SecurityPage.apiKeys) {
      loading = false;
      return;
    }
    if (!loading) setState(() => loading = true);
    if (page == SecurityPage.sessions) {
      await _sessions(user);
    } else if (page == SecurityPage.factors) {
      await Future.wait([_factors(user), _keys(user)]);
      if (mounted) setState(() => loading = false);
    } else if (page == SecurityPage.apiKeys) {
      await _apiKeys(user);
    }
  }

  Future<void> manageKey([String? id]) => _sessionsManageKey(id);

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (_) {
      if (mounted) {
        IntrovertNotificationService.show(
          context,
          t(
            'İşlem tamamlanamadı. Bağlantını ve doğrulama bilgilerini kontrol et.',
            'Could not finish. Check your connection and verification details.',
          ),
          type: NotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> action(
    String verb, {
    Map? device,
    Map<String, dynamic> extra = const {},
  }) async {
    final user = account!;
    if (verb != 'alerts') {
      final yes = await showPreferencePanel<bool>(
        context,
        switch (verb) {
          'all' => t(
            'Bu cihaz dahil tüm cihazlardan çıkılsın mı?',
            'Sign out on every device including this one?',
          ),
          'others' => t(
            'Diğer cihazlardan çıkılsın mı?',
            'Sign out on other devices?',
          ),
          'codes' => t(
            'Yeni kodlar önceki kodları geçersiz kılar.',
            'New codes will replace existing codes.',
          ),
          _ => t('Bu oturum sonlandırılsın mı?', 'End this session?'),
        },
        (ctx) => PanelButton(
          AppLocalizations.of(ctx)!.confirm,
          () => Navigator.pop(ctx, true),
          danger: true,
        ),
      );
      if (!mounted || yes != true) return;
    }
    if (!await verifyIdentity(context, expected: user) || !mounted) return;
    final res = await Devices.call(user, verb, {
      if (device != null) ...{'id': device['id'], 'at': device['at']},
      ...extra,
    });
    if (!mounted) return;
    if (verb == 'all') {
      await context.read<AppInitializer>().signOut();
      return;
    }
    if (verb == 'codes') {
      final codes = (res['codes'] as List).cast<String>();
      await showPreferencePanel<void>(
        context,
        t('Kurtarma kodları', 'Recovery codes'),
        (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                'Bu kodlar yalnızca bir kez gösterilir. Güvenli bir yerde sakla. Doğrulayıcına erişemezsen girişte kurtarma kodunu ve e-postanı kullan.',
                'These codes appear once. Keep them safe. Use a code and your email to recover access at sign-in.',
              ),
            ),
            const SizedBox(height: 16),
            SelectableText(
              codes.join('\n'),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.9,
              ),
            ),
          ],
        ),
      );
    }
    await load();
  }

  String interval(int m) => m == 0
      ? t('Anında', 'Immediately')
      : m == 60
      ? t('1 saat', '1 hour')
      : '$m ${t("dk", "min")}';
  Future<void> timeout() async {
    final m = await showPreferencePanel<int>(
      context,
      t('Otomatik kilit', 'Auto-lock'),
      (ctx) => Column(
        children: [
          for (final n in DeviceLock.times)
            SettingRow(
              interval(n),
              () => Navigator.pop(ctx, n),
              trailing: n == lock.minutes
                  ? const SelectionTick()
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
    if (m != null && mounted) await lock.change(context, m);
  }

  Widget toggle(
    String name,
    IconData icon,
    bool value,
    Future<void> Function() onTap,
  ) => SettingRow(
    name,
    () => run(onTap),
    icon: icon,
    trailing: Switch.adaptive(value: value, onChanged: (_) => run(onTap)),
  );
  Widget note(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        height: 1.4,
        color: AppColors.quinaryColor,
      ),
    ),
  );
  Widget deviceRow(Map entry, {bool history = false}) =>
      _sessionsDeviceRow(entry, history: history);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final user = account;
    final signed = user != null && !user.isAnonymous;
    final d = data;
    final minutes = lock.minutes;
    AppColors.watch(context);
    final privacy = Pref.privacy.enabled;
    return AbsorbPointer(
      absorbing: busy,
      child: AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : CortexMotion.fade,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBusy(busy || loading),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : CortexMotion.fade,
              child: Column(
                key: ValueKey((widget.page, loading, unavailable, passkeysSupported)),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          if (widget.page == SecurityPage.device) ...[
            SettingGroup([
              if (mobileSecurity)
                SettingRow(
                  t('Uygulama kilidi', 'App lock'),
                  () => run(minutes == null ? () => lock.change(context, 0) : timeout),
                  icon: Icons.lock_outline,
                  value: minutes == null ? null : interval(minutes),
                  trailing: Switch.adaptive(
                    value: minutes != null,
                    onChanged: (enabled) =>
                        run(() => lock.change(context, enabled ? 0 : null)),
                  ),
                ),
              toggle(
                l.prefPrivacy,
                Icons.visibility_off_outlined,
                privacy,
                () => Preferences.instance.apply({
                  Pref.privacy: privacy ? 0 : 1,
                }),
              ),
            ]),
          ],
          if (!signed && widget.page != SecurityPage.device)
            note(
              t(
                'Hesap güvenliğini yönetmek için giriş yap.',
                'Sign in to manage account security.',
              ),
            ),
          if (signed) ...[
            if (mobileSecurity && widget.page == SecurityPage.factors) ...[
              SettingLabel(
                t('İki aşamalı doğrulama', 'Two-step verification'),
              ),
              if (!user.emailVerified)
                note(
                  t(
                    'Önce e-posta adresini doğrula.',
                    'Verify your email first.',
                  ),
                )
              else if (factors != null)
                SettingGroup([
                  if (factors!.isEmpty)
                    SettingRow(
                      t(
                        'Doğrulayıcı uygulama ekle',
                        'Add authenticator',
                      ),
                      () => run(() => _changeFactor(user, null)),
                      icon: Icons.security_rounded,
                    ),
                  for (final f in factors!)
                    SettingRow(
                      f.displayName ?? 'Authenticator',
                      () => run(() => _changeFactor(user, f)),
                      value: t('Yönet', 'Manage'),
                      icon: Icons.verified_user_outlined,
                    ),
                  if (factors!.isNotEmpty)
                    SettingRow(
                      t('Kurtarma kodları', 'Recovery codes'),
                      () => run(() => action('codes')),
                      icon: Icons.key_rounded,
                    ),
                ])
              else if (!loading)
                note(
                  t(
                    'Doğrulayıcı bilgileri alınamadı.',
                    'Authenticator details unavailable.',
                  ),
                ),
              SettingLabel(t('Geçiş anahtarları', 'Passkeys')),
              if (passkeysSupported == null)
                const SizedBox.shrink()
              else if (passkeysSupported == false)
                note(
                  t(
                    'Bu cihaz veya sunucu şu an geçiş anahtarlarını desteklemiyor.',
                    'Passkeys are unavailable on this device or server.',
                  ),
                )
              else if (passkeys == null)
                SettingGroup([
                  SettingRow(
                    t('Tekrar dene', 'Retry'),
                    () => run(load),
                    icon: Icons.refresh,
                  ),
                ])
              else ...[
                if (user.emailVerified && factors?.isEmpty == true ||
                    passkeys!.isNotEmpty)
                  SettingGroup([
                    for (final entry in passkeys!)
                      SettingRow(
                        MaterialLocalizations.of(context)
                            .formatShortDate(
                              DateTime.fromMillisecondsSinceEpoch(
                                entry['created'] as int,
                              ),
                            ),
                        () =>
                            run(() => manageKey(entry['id'] as String)),
                        icon: Icons.key_rounded,
                        value: t('Kaldır', 'Remove'),
                      ),
                    if (user.emailVerified && factors?.isEmpty == true)
                      SettingRow(
                        t('Geçiş anahtarı ekle', 'Add a passkey'),
                        () => run(() => manageKey()),
                        icon: Icons.add_rounded,
                      ),
                  ]),
                if (factors?.isNotEmpty == true)
                  note(
                    t(
                      'İki aşamalı doğrulama açıkken giriş için doğrulayıcını kullan.',
                      'Use your authenticator while two-step verification is enabled.',
                    ),
                  ),
                if (!user.emailVerified)
                  note(
                    t(
                      'Önce e-posta adresini doğrula.',
                      'Verify your email first.',
                    ),
                  ),
              ],
            ],
            if (mobileSecurity && widget.page == SecurityPage.sessions) ...[
              if (unavailable)
                SettingGroup([
                  SettingRow(
                    switch (sessionFailure) {
                      'not-found' => t('Oturum hizmeti henüz etkin değil. Tekrar dene',
                          'Session service is not deployed. Retry'),
                      'unauthenticated' => t('Oturumu doğrulamak için yeniden giriş yap.',
                          'Sign in again to verify this session.'),
                      _ => t('Oturumlar yüklenemedi. Tekrar dene',
                          'Sessions unavailable. Retry'),
                    },
                    () => run(() => _sessions(user)),
                    icon: Icons.refresh,
                  ),
                ]),
              if (d != null && !unavailable) ...[
                SettingGroup([
                  for (final device in d['devices'])
                    deviceRow(device as Map),
                  SettingRow(
                    t(
                      'Diğer cihazlardan çıkış yap',
                      'Sign out other devices',
                    ),
                    () => run(() => action('others')),
                    icon: Icons.devices,
                  ),
                  SettingRow(
                    t(
                      'Tüm cihazlardan çıkış yap',
                      'Sign out everywhere',
                    ),
                    () => run(() => action('all')),
                    icon: Icons.logout,
                    danger: true,
                  ),
                ]),
                SettingLabel(t('Giriş uyarıları', 'Sign-in alerts')),
                SettingGroup([
                  for (final key in ['newPush', 'unusualPush'])
                    toggle(
                      key == 'newPush'
                          ? t(
                              'Yeni cihaz bildirimi',
                              'New device notification',
                            )
                          : t(
                              'Şüpheli giriş bildirimi',
                              'Unusual sign-in notification',
                            ),
                      Icons.notifications_outlined,
                      d[key] == true,
                      () => action(
                        'alerts',
                        extra: {
                          'newPush': d['newPush'],
                          'unusualPush': d['unusualPush'],
                          key: d[key] != true,
                        },
                      ),
                    ),
                ]),
                note(
                  t(
                    'Uygulama bildirimleri isteğe bağlıdır. Güvenlik e-postaları doğrulanmış adresine gönderilir.',
                    'Push alerts are optional. Security emails go to your verified address.',
                  ),
                ),
              ],
              if (failed.isNotEmpty || d != null && !unavailable) ...[
                SettingLabel(t('Giriş geçmişi', 'Sign-in history')),
                SettingGroup([
                  for (final e
                      in [
                        if (d != null && !unavailable)
                          ...(d['history'] as List).cast<Map>(),
                        for (final time in failed)
                          {
                            'label': t('Bu cihaz', 'This device'),
                            'type': 'failed',
                            'seen': time,
                          },
                      ]..sort(
                        (a, b) => (b['seen'] as int).compareTo(
                          a['seen'] as int,
                        ),
                      ))
                    deviceRow(e, history: true),
                ]),
                note(
                  t(
                    'Başarısız e-posta girişleri yalnızca bu cihazda gösterilir.',
                    'Failed email sign-ins are shown on this device only.',
                  ),
                ),
              ],
            ],
            if (widget.page == SecurityPage.apiKeys) ...[
              if (apiKeyError != null)
                SettingGroup([
                  SettingRow(
                    t(
                      'Anahtarlar yüklenemedi. Tekrar dene',
                      'API keys unavailable. Retry',
                    ),
                    () => run(load),
                    icon: Icons.refresh,
                  ),
                ])
              else if (apiKeys != null) ...[
                if (apiKeys!.isEmpty)
                  note(
                    t(
                      'Henüz anahtarın yok. Yeni bir anahtar oluştur.',
                      'You have no keys yet. Create one.',
                    ),
                  )
                else
                  SettingGroup([
                    for (final entry in apiKeys!)
                      SettingRow(
                        (entry['label'] as String?)?.isNotEmpty == true
                            ? entry['label'] as String
                            : 'Cortex',
                        () => run(() => _revokeApiKey(user, entry)),
                        value: '${entry['prefix']}…',
                        icon: Icons.key_rounded,
                        danger: true,
                      ),
                  ]),
                SettingGroup([
                  SettingRow(
                    t('Yeni anahtar oluştur', 'Create API key'),
                    () => run(() => _createApiKey(user)),
                    icon: Icons.add_rounded,
                  ),
                ]),
                note(
                  t(
                    'Anahtarı yalnızca oluşturduğunda bir kez görürsün. Kimseyle paylaşma.',
                    'You see the key only once after you create it. Do not share it.',
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
      ),
      ],
      ),
      ),
    );
  }

  void _updateView(void Function() change) => setState(change);
}
