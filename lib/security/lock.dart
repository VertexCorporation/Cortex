import '../settings/widgets/panel.dart' show PanelButton;
import 'package:cortex/brand/icon.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import '../theme.dart';
import '../glass.dart';
import 'media_vault.dart';

bool get mobileSecurity =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
String securityText(BuildContext c, String tr, String en) =>
    Localizations.localeOf(c).languageCode == 'tr' ? tr : en;

class DeviceLock extends ChangeNotifier {
  static final instance = DeviceLock();
  static const times = [0, 1, 5, 15, 30, 60];
  static const storage = FlutterSecureStorage();
  static const key = 'cortex.lock.minutes.v1';
  int? minutes;
  bool ready = false, locked = true, authenticating = false;
  Future<void> load() async {
    if (!mobileSecurity) {
      ready = true;
      locked = false;
      return;
    }
    try {
      final raw = await storage.read(key: key);
      minutes = raw == null ? null : int.tryParse(raw) ?? 0;
      if (minutes != null && !times.contains(minutes)) minutes = 0;
      ready = true;
      locked = minutes != null;
    } catch (_) {
      ready = false;
      locked = true;
    }
    notifyListeners();
  }

  Future<bool> authenticate(BuildContext c) async {
    if (authenticating) return false;
    authenticating = true;
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: securityText(
          c,
          'Cortex için kimliğini doğrula',
          'Verify your identity for Cortex',
        ),
        authMessages: [
          AndroidAuthMessages(
            signInTitle: securityText(c, 'Cortex kilidini aç', 'Unlock Cortex'),
            signInHint: securityText(
              c,
              'Kimliğini doğrula',
              'Verify your identity',
            ),
            cancelButton: securityText(c, 'Vazgeç', 'Cancel'),
          ),
          IOSAuthMessages(
            localizedFallbackTitle: securityText(
              c,
              'Cihaz kodunu kullan',
              'Use device passcode',
            ),
          ),
        ],
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    } finally {
      authenticating = false;
    }
  }

  Future<void> change(BuildContext c, int? value) async {
    if (!ready || !await authenticate(c)) {
      throw StateError('Device authentication required');
    }
    if (value == null) {
      await storage.delete(key: key);
    } else {
      await storage.write(key: key, value: value.toString());
    }
    minutes = value;
    locked = false;
    notifyListeners();
  }
}

class SecurityGate extends StatefulWidget {
  final Widget child;
  const SecurityGate({super.key, required this.child});
  @override
  State<SecurityGate> createState() => _SecurityGateState();
}

class _SecurityGateState extends State<SecurityGate>
    with WidgetsBindingObserver {
  final lock = DeviceLock.instance;
  Timer? timer;
  final idle = Stopwatch();
  bool busy = false, hidden = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lock.addListener(changed);
    if (!lock.ready) {
      unawaited(lock.load());
    } else {
      changed();
    }
  }

  void changed() {
    if (!mounted) return;
    setState(() {});
    reset();
    if (lock.locked && lock.ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unlock();
      });
    }
  }

  void reset() {
    timer?.cancel();
    final m = lock.minutes;
    if (m != null && m > 0 && !lock.locked && !hidden) {
      idle
        ..reset()
        ..start();
      timer = Timer(Duration(minutes: m), engage);
    }
  }

  Future<void> _cleanup = Future.value();

  void engage() {
    if (!mounted || lock.minutes == null || lock.locked) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => lock.locked = true);
    _cleanup = MediaVault.hidePreviews();
  }

  Future<void> unlock() async {
    if (busy || !lock.locked || hidden) return;
    setState(() => busy = true);
    if (!lock.ready) {
      await lock.load();
    }
    if (mounted &&
        lock.ready &&
        lock.locked &&
        await lock.authenticate(context)) {
      await _cleanup;
      if (!mounted || hidden) {
        if (mounted) setState(() => busy = false);
        return;
      }
      lock.locked = false;
      unawaited(MediaVault.resumePreviews());
    }
    if (mounted) {
      setState(() => busy = false);
      reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final m = lock.minutes;
      if (hidden &&
          m != null &&
          (m == 0 || idle.elapsed >= Duration(minutes: m))) {
        engage();
      }
      if (hidden) {
        setState(() => hidden = false);
        // Leaving and returning is not user input. Keep the original idle deadline.
        if (lock.locked) unlock();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (lock.minutes != null && !lock.authenticating && !hidden) {
        setState(() => hidden = true);
        if (lock.minutes == 0) engage();
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    lock.removeListener(changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cover = lock.locked || hidden;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: cover,
          child: ExcludeFocus(
            excluding: cover,
            child: Listener(
              onPointerDown: (_) => reset(),
              onPointerMove: (_) => reset(),
              onPointerSignal: (_) => reset(),
              child: Focus(
                canRequestFocus: false,
                onKeyEvent: (_, _) {
                  reset();
                  return KeyEventResult.ignored;
                },
                child: widget.child,
              ),
            ),
          ),
        ),
        if (cover)
          Material(
            color: AppColors.background,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VertexIcon(
                    Icons.lock_outline,
                    size: 42,
                    color: CortexGlass.ink,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 220,
                    child: PanelButton(
                      securityText(context, 'Kilidi aç', 'Unlock'),
                      busy ? null : unlock,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
