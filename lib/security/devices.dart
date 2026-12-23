import 'package:flutter/foundation.dart';

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../initialization.dart';
import 'lock.dart';

class Devices {
  static const storage = FlutterSecureStorage();
  static Future<String>? _install;
  static Future<String> _getId() async {
    const key = 'security.install.v1';
    final saved = await storage.read(key: key);
    if (saved != null) return saved;
    final value = const Uuid().v4();
    await storage.write(key: key, value: value);
    return value;
  }

  static String _failureKey(String email) =>
      'security.failure.${sha256.convert(utf8.encode(email.trim().toLowerCase()))}';

  static Future<List<int>> failures(String? email) async {
    if (!mobileSecurity || email == null) return [];
    try {
      final raw = await storage.read(key: _failureKey(email));
      if (raw == null) return [];
      final cutoff = DateTime.now()
          .subtract(const Duration(days: 30))
          .millisecondsSinceEpoch;
      return (jsonDecode(raw) as List)
          .whereType<int>()
          .where((v) => v > cutoff)
          .take(10)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> recordFailure(String email) async {
    if (!mobileSecurity) return;
    try {
      final values = await failures(email);
      await storage.write(
        key: _failureKey(email),
        value: jsonEncode([
          DateTime.now().millisecondsSinceEpoch,
          ...values.take(9),
        ]),
      );
    } catch (_) {
      /* Storage errors must not prevent a retry. */
    }
  }

  static Future<Map> call(
    User account,
    String action, [
    Map<String, dynamic> data = const {},
  ]) async {
    final id = await (_install ??= _getId().whenComplete(
      () => _install = null,
    ));
    final info = DeviceInfoPlugin();
    String label = 'Cortex', os = 'Mobile';
    if (defaultTargetPlatform == TargetPlatform.android) {
      final d = await info.androidInfo;
      label = d.model;
      os = 'Android ${d.version.release}';
    } else {
      final d = await info.iosInfo;
      label = d.utsname.machine;
      os = 'iOS ${d.systemVersion}';
    }
    if (FirebaseAuth.instance.currentUser?.uid != account.uid) {
      throw StateError('Account changed');
    }
    final result = await FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable('cortexSecurity')
        .call({
          'owner': account.uid,
          'action': action,
          'install': id,
          'label': label,
          'os': os,
          ...data,
        });
    if (FirebaseAuth.instance.currentUser?.uid != account.uid) {
      throw StateError('Account changed');
    }
    return result.data as Map;
  }
}

class SessionMonitor extends StatefulWidget {
  final Widget child;
  const SessionMonitor({required this.child, super.key});
  @override
  State<SessionMonitor> createState() => _SessionMonitorState();
}

class _SessionMonitorState extends State<SessionMonitor>
    with WidgetsBindingObserver {
  StreamSubscription<User?>? subscription;
  Timer? timer;
  bool checking = false, pending = false;
  @override
  void initState() {
    super.initState();
    if (!mobileSecurity) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(Devices.storage.delete(key: 'password').catchError((_) {}));
    subscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      check();
    });
    timer = Timer.periodic(const Duration(minutes: 15), (_) => check());
  }

  Future<void> check() async {
    final account = FirebaseAuth.instance.currentUser;
    if (account == null || account.isAnonymous || !mounted) return;
    if (checking) {
      pending = true;
      return;
    }
    final login = account.metadata.lastSignInTime;
    checking = true;
    try {
      await Devices.call(account, 'register');
    } on FirebaseFunctionsException catch (e) {
      if (e.details is Map &&
          e.details['reason'] == 'session-revoked' &&
          mounted &&
          FirebaseAuth.instance.currentUser?.uid == account.uid &&
          FirebaseAuth.instance.currentUser?.metadata.lastSignInTime == login) {
        await context.read<AppInitializer>().signOut();
      }
    } catch (_) {
      /* Retry when the app resumes. */
    } finally {
      checking = false;
      if (pending && mounted) {
        pending = false;
        unawaited(check());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  @override
  void dispose() {
    subscription?.cancel();
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
