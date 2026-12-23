import '../appbar.dart';
import '../design.dart';
import '../fog.dart';
import '../glass.dart';
import 'package:cortex/brand/icon.dart';
import 'passkeys.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../initialization.dart';
import '../l10n/app_localizations.dart';
import '../routes.dart';
import '../sheet.dart';
import '../theme.dart';
import '../settings/preferences.dart';
import '../settings/sections/user.dart';
import '../settings/widgets/panel.dart';
import 'lock.dart';
import 'identity.dart';
import 'devices.dart';
import 'device_summary.dart';

void openSecurity(BuildContext context) {
  Navigator.of(context).push(
    SlideRightRoute(
      page: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        initialData: FirebaseAuth.instance.currentUser,
        builder: (_, snap) => SecurityScreen(key: ValueKey(snap.data?.uid)),
      ),
    ),
  );
}

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityState();
}

class _SecurityState extends State<SecurityScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  final lock = DeviceLock.instance;
  final account = FirebaseAuth.instance.currentUser;
  bool busy = false, unavailable = false, loading = true;
  Map? data;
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
    if (user == null || user.isAnonymous || !mobileSecurity) return;
    failed = await Devices.failures(user.email);
    if (!mounted) return;
    try {
      factors = (await user.multiFactor.getEnrolledFactors())
          .whereType<TotpMultiFactorInfo>()
          .toList();
    } catch (_) {
      factors = null;
    }
    if (mounted) setState(() {});
    try {
      data = await Devices.call(user, 'list');
      unavailable = false;
    } catch (_) {
      unavailable = true;
    }
    if (mounted) setState(() => loading = false);
    if (!mounted) return;
    passkeysSupported = await CortexPasskeys.supported();
    if (passkeysSupported == true) {
      try {
        passkeys = await CortexPasskeys.list(user);
      } catch (_) {
        passkeys = null;
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> manageKey([String? id]) async {
    final user = account!;
    if (id != null) {
      final ok = await showPreferencePanel<bool>(
        context,
        t('Geçiş anahtarını kaldır?', 'Remove passkey?'),
        (ctx) => PanelButton(
          t('Kaldır', 'Remove'),
          () => Navigator.pop(ctx, true),
          danger: true,
        ),
      );
      if (ok != true || !mounted) return;
    }
    if (!await verifyIdentity(context, expected: user) || !mounted) return;
    if (id == null) {
      await CortexPasskeys.add(user);
    } else {
      await CortexPasskeys.remove(user, id);
    }
    passkeys = await CortexPasskeys.list(user);
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'İşlem tamamlanamadı. Bağlantını ve doğrulama bilgilerini kontrol et.',
                'Could not finish. Check your connection and verification details.',
              ),
            ),
          ),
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
                  ? const VertexIcon(Icons.check_rounded)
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
  Widget get progress => LinearProgressIndicator(
    minHeight: 2,
    color: AppColors.action,
    backgroundColor: Colors.transparent,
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
  Widget deviceRow(Map entry, {bool history = false}) {
    final at = DateTime.fromMillisecondsSinceEpoch(entry['seen'] as int);
    final fmt = MaterialLocalizations.of(context);
    final current = entry['current'] == true;
    final status = history
        ? switch (entry['type']) {
            'unusual' => t('Olağan dışı giriş', 'Unusual sign-in'),
            'failed' => t('Başarısız giriş', 'Failed sign-in'),
            'new' => t('Yeni cihaz', 'New device'),
            _ => t('Doğrulandı', 'Verified'),
          }
        : current
        ? t('Bu cihaz', 'This device')
        : null;
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 8),
      iconColor: CortexGlass.ink,
      textColor: CortexGlass.ink,
      leading: const VertexIcon(Icons.smartphone_rounded, size: CortexDesign.icon),
      title: Text(entry['label'] as String),
      subtitle: Text(
        [
          status,
          entry['os'],
          entry['region'],
          fmt.formatShortDate(at),
          fmt.formatTimeOfDay(TimeOfDay.fromDateTime(at)),
        ].whereType<String>().join(' · '),
      ),
      trailing: current || history
          ? null
          : IconButton(
              tooltip: t('Oturumu kapat', 'End session'),
              onPressed: () => run(() => action('revoke', device: entry)),
              icon: const VertexIcon(Icons.logout_rounded),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final user = account;
    final signed = user != null && !user.isAnonymous;
    final d = data;
    final minutes = lock.minutes;
    AppColors.watch(context);
    final gutter = CortexDesign.gutter(MediaQuery.sizeOf(context).width);
    final privacy = Pref.privacy.enabled;
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: CortexAppBar(
        titleText: l.security,
        leadingMode: CortexLeadingMode.back,
        scrollController: _scroll,
      ),
      body: ScrollFog(
        scrollController: _scroll,
        showTop: false,
        bottomFogHeight: 20,
        child: SafeArea(
          bottom: false,
          child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: AbsorbPointer(
              absorbing: busy,
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(
                  gutter, 8, gutter, MediaQuery.paddingOf(context).bottom + 24,
                ),
                physics: const ClampingScrollPhysics(),
                children: [
                  AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : CortexMotion.fade,
                    child: busy ? progress : const SizedBox(height: 2),
                  ),
                  if (mobileSecurity) ...[
                    DeviceSummary(
                      lockedOnExit: minutes,
                      privatePreview: privacy,
                    ),
                    SettingLabel(t('Bu cihaz', 'This device')),
                    SettingGroup([
                      toggle(
                        t('Uygulama kilidi', 'App lock'),
                        Icons.lock_outline,
                        minutes != null,
                        () => lock.change(context, minutes == null ? 0 : null),
                      ),
                      if (minutes != null)
                        SettingRow(
                          t('Otomatik kilit', 'Auto-lock'),
                          () => run(timeout),
                          value: interval(minutes),
                          icon: Icons.timer_outlined,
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
                    note(
                      t(
                        'Kilit için parmak izi, yüz tanıma veya cihaz ekran kilidini kullan. Anında seçeneği, uygulamadan ayrıldığında kilitler.',
                        'Use biometrics or the device screen lock. Immediately locks Cortex when you leave the app.',
                      ),
                    ),
                  ],
                  if (!signed)
                    note(
                      t(
                        'Hesap güvenliğini yönetmek için giriş yap.',
                        'Sign in to manage account security.',
                      ),
                    ),
                  if (signed) ...[
                    const SizedBox(height: 20),
                    const SecuritySection(showTitle: false),
                    if (mobileSecurity) ...[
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
                              () => run(() async {
                                await manageFactor(context, user, null);
                                if (!mounted) return;
                                await load();
                                if (mounted &&
                                    factors?.isNotEmpty == true &&
                                    data != null &&
                                    !unavailable) {
                                  await action('codes');
                                }
                              }),
                              icon: Icons.security_rounded,
                            ),
                          for (final f in factors!)
                            SettingRow(
                              f.displayName ?? 'Authenticator',
                              () => run(() async {
                                await manageFactor(context, user, f);
                                await load();
                              }),
                              value: t('Yönet', 'Manage'),
                              icon: Icons.verified_user_outlined,
                            ),
                          if (factors!.isNotEmpty && d != null)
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
                        progress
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
                      SettingLabel(t('Aktif oturumlar', 'Active sessions')),
                      if (loading) progress,
                      if (unavailable)
                        SettingGroup([
                          SettingRow(
                            t(
                              'Oturumlar yüklenemedi. Tekrar dene',
                              'Sessions unavailable. Retry',
                            ),
                            () => run(load),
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
                  ],
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
