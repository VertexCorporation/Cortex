import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

Future<void>? _initialized;

Future<AuthCredential> requestGoogleCredential() async {
  final google = GoogleSignIn.instance;
  final random = Random.secure();
  try {
    await (_initialized ??= google.initialize(
      serverClientId: '561391430514-nqjp6jl1s9oqi8ddg2fhm83lbvg94qca.apps.googleusercontent.com',
      nonce: base64Url.encode(List.generate(32, (_) => random.nextInt(256))),
    ));
  } catch (_) {
    _initialized = null;
    rethrow;
  }
  final selected = await google.authenticate();
  final token = selected.authentication.idToken;
  if (token == null) throw FirebaseAuthException(code: 'missing-id-token');
  return GoogleAuthProvider.credential(idToken: token);
}
