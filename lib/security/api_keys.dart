import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Personal Cortex API keys managed through the `cortexApiKeys` callable.
/// The server stores only a hash and returns the plaintext key once.
class CortexApiKeys {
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
         .httpsCallable('cortexApiKeys', options: HttpsCallableOptions(
          timeout: const Duration(seconds: 20),
        ))
        .call({'action': action, if (user != null) 'owner': user.uid, ...args});
    validate();
    return result.data as Map;
  }

  static Future<List<Map>> list(User user) async =>
      ((await _call('list', user: user))['keys'] as List).cast<Map>();

  static Future<Map<String, dynamic>> create(User user, String label) async =>
      Map<String, dynamic>.from(
        await _call('create', user: user, args: {'label': label}),
      );

  static Future<void> revoke(User user, String id) async {
    await _call('revoke', user: user, args: {'id': id});
  }
}
