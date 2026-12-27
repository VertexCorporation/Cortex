import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:passkeys/authenticator.dart';
import 'package:passkeys/types.dart';

import 'lock.dart';

class CortexPasskeys {
  static Future<Map> _call(
    String action, {
    User? user,
    Map<String, dynamic> args = const {},
  }) async {
    void validate() {
      if (user != null && FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw StateError('Account changed');
      }
    }

    validate();
    final result = await FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable('cortexPasskeys')
        .call({'action': action, if (user != null) 'owner': user.uid, ...args});
    validate();
    return result.data as Map;
  }

  static Future<bool> supported() async {
    if (!mobileSecurity) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        const bool.fromEnvironment('CORTEX_DISABLE_IOS_PASSKEYS')) {
      return false;
    }
    try {
      final api = PasskeyAuthenticator().getAvailability();
      final android = defaultTargetPlatform == TargetPlatform.android;
      if (android
          ? !(await api.android()).hasPasskeySupport
          : !(await api.iOS()).hasPasskeySupport) {
        return false;
      }
      final cfg = await _call('available').timeout(const Duration(seconds: 6));
      return cfg['enabled'] == true && (!android || cfg['android'] == true);
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map>> list(User user) async =>
      ((await _call('list', user: user))['keys'] as List).cast<Map>();

  static Future<void> remove(User user, String id) async {
    await _call('remove', user: user, args: {'id': id});
  }

  static Future<void> add(User user) async {
    final start = await _call('startRegister', user: user);
    final result = await PasskeyAuthenticator().register(
      RegisterRequestType.fromJsonString(start['options'] as String),
    );
    await _call(
      'finishRegister',
      user: user,
      args: {'ticket': start['ticket'], 'response': result.toJson()},
    );
  }

  static Future<void> login() async {
    final auth = FirebaseAuth.instance;
    final previous = auth.currentUser?.uid;
    final start = await _call('startLogin');
    final result = await PasskeyAuthenticator().authenticate(
      AuthenticateRequestType.fromJsonString(
        start['options'] as String,
        preferImmediatelyAvailableCredentials: false,
      ),
    );
    final finish = await _call(
      'finishLogin',
      args: {'ticket': start['ticket'], 'response': result.toJson()},
    );
    if (auth.currentUser?.uid != previous) throw StateError('Account changed');
    await auth.signInWithCustomToken(finish['customToken'] as String);
  }
}

class PasskeyEntry extends StatefulWidget {
  const PasskeyEntry({super.key, required this.builder});
  final Widget Function(String) builder;
  @override
  State<PasskeyEntry> createState() => _PasskeyEntryState();
}

class _PasskeyEntryState extends State<PasskeyEntry> {
  final availability = CortexPasskeys.supported();
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: availability,
    builder: (c, snap) => snap.data == true
        ? widget.builder(
            securityText(
              c,
              'Geçiş anahtarıyla giriş yap',
              'Sign in with a passkey',
            ),
          )
        : const SizedBox.shrink(),
  );
}
