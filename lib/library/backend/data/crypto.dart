// models/backend/crypto.dart
// This class centralizes all cryptographic operations for the app.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';

class CryptoHelper {
  static const int _saltLength = 16;
  static const int _iterations = 100000;

  /// Encrypts user-created model data off the UI isolate. Key derivation uses
  /// 100,000 HMAC rounds and can otherwise block input on slower devices.
  static Future<String?> encrypt(String plainText, String userId) {
    return compute(_encryptModelData, <String, String>{
      'plainText': plainText,
      'userId': userId,
    });
  }

  /// Decrypts user-created model data off the UI isolate for the same reason.
  static Future<String?> decrypt(String combined, String userId) {
    return compute(_decryptModelData, <String, String>{
      'combined': combined,
      'userId': userId,
    });
  }

  // Generates the existing key format. Keep this derivation unchanged so data
  // encrypted by earlier app versions remains readable.
  static enc.Key _generateKey(String userId, List<int> salt) {
    final keyMaterial = utf8.encode(userId);
    final hmac = Hmac(sha256, keyMaterial);
    var digest = hmac.convert(salt).bytes;
    for (int i = 1; i < _iterations; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return enc.Key.fromBase64(base64.encode(digest.sublist(0, 32)));
  }
}

String? _encryptModelData(Map<String, String> input) {
  try {
    final random = Random.secure();
    final salt = List<int>.generate(
      CryptoHelper._saltLength,
      (_) => random.nextInt(256),
    );
    final key = CryptoHelper._generateKey(input['userId']!, salt);
    final iv = enc.IV.fromLength(16);
    final encrypter = enc.Encrypter(enc.AES(key));
    final encrypted = encrypter.encrypt(input['plainText']!, iv: iv);
    return '${base64.encode(salt)}:${iv.base64}:${encrypted.base64}';
  } catch (e) {
    debugPrint("[CryptoHelper] Encryption failed: $e");
    return null;
  }
}

String? _decryptModelData(Map<String, String> input) {
  try {
    final parts = input['combined']!.split(':');
    if (parts.length != 3) throw Exception("Invalid encrypted format.");

    final salt = base64.decode(parts[0]);
    final iv = enc.IV.fromBase64(parts[1]);
    final encryptedText = enc.Encrypted.fromBase64(parts[2]);
    final key = CryptoHelper._generateKey(input['userId']!, salt);
    final encrypter = enc.Encrypter(enc.AES(key));
    return encrypter.decrypt(encryptedText, iv: iv);
  } catch (e) {
    debugPrint("[CryptoHelper] Decryption failed (likely wrong user key): $e");
    return null;
  }
}
