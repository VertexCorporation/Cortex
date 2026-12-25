part of '../screen.dart';

extension _SecurityStateSessions on _SecurityState {
  Future<void> _sessions(User user) async {
    try {
      failed = await Devices.failures(user.email);
      if (!mounted) return;
      try {
        data = await Devices.call(user, 'list');
      } on FirebaseFunctionsException catch (e) {
        if (e.details is Map && e.details['reason'] == 'session-revoked') rethrow;
        if (e.code == 'unauthenticated') {
          await user.getIdToken(true);
          await FirebaseAppCheck.instance.getToken(true);
        } else if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
          await Future<void>.delayed(const Duration(milliseconds: 650));
        } else {
          rethrow;
        }
        if (!mounted) return;
        data = await Devices.call(user, 'list');
      }
      sessionFailure = null;
      unavailable = false;
    } catch (e) {
      data = null;
      sessionFailure = e is FirebaseFunctionsException ? e.code : null;
      unavailable = true;
      debugPrint('Session list: ${e is FirebaseFunctionsException ? e.code : e.runtimeType}');
    } finally {
      if (mounted) _updateView(() => loading = false);
    }
  }

  Future<void> _factors(User user) async {
    try {
      factors = (await user.multiFactor.getEnrolledFactors())
          .whereType<TotpMultiFactorInfo>().toList();
    } catch (_) {
      factors = null;
    }
    if (mounted) _updateView(() {});
  }

  Future<void> _keys(User user) async {
    try {
      passkeysSupported = await CortexPasskeys.supported();
      if (passkeysSupported == true && mounted) {
        passkeys = await CortexPasskeys.list(user);
      }
    } catch (_) {
      passkeysSupported ??= false;
      passkeys = null;
    }
    if (mounted) _updateView(() {});
  }

  Future<void> _changeFactor(User user, TotpMultiFactorInfo? factor) async {
    try {
      if (!await manageFactor(context, user, factor) || !mounted) return;
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final message = switch (e.code) {
        'invalid-verification-code' || 'invalid-argument' =>
          t('Kodu kontrol edip tekrar dene.', 'Check your code and try again.'),
        'operation-not-allowed' || 'configuration-not-found' =>
          t('Doğrulayıcı hizmeti etkin değil.', 'Authenticator service is not enabled.'),
        'requires-recent-login' =>
          t('Tekrar giriş yapıp dene.', 'Sign in again and retry.'),
        _ => t('Doğrulayıcı güncellenemedi.', 'Could not update authenticator.'),
      };
      debugPrint('Authenticator: ${e.code}');
      IntrovertNotificationService.show(context, message, type: NotificationType.error);
      return;
    }
    IntrovertNotificationService.show(
      context,
      factor == null
          ? t('Doğrulayıcı eklendi. Kurtarma kodlarını kaydet.', 'Authenticator added. Save your recovery codes.')
          : t('Doğrulayıcı kaldırıldı.', 'Authenticator removed.'),
      type: NotificationType.success,
    );
    await _factors(user);
    if (mounted) await _sessions(user);
  }

  Future<void> _sessionsManageKey([String? id]) async {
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

  Widget _sessionsDeviceRow(Map entry, {bool history = false}) {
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
}
