import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

enum CheckStage { activate, read, refresh, rejected }
enum CheckIssue {
  empty, timeout, network, throttled, denied, notRegistered,
  providerMissing, playServices, integrity, sdk, serverRejected,
}

// Never forward an SDK message, response, token, account or request to Crashlytics.
CheckIssue classifyCheckError(Object error) {
  if (error is TimeoutException) return CheckIssue.timeout;
  final text = error.toString().toLowerCase();
  if (text.contains('too many') || text.contains('429') ||
      text.contains('throttl') || text.contains('quota')) {
    return CheckIssue.throttled;
  }
  if (text.contains('not registered') || text.contains('unregistered')) {
    return CheckIssue.notRegistered;
  }
  if (text.contains('no appcheckprovider') || text.contains('no app check provider')) {
    return CheckIssue.providerMissing;
  }
  if (text.contains('play services') || text.contains('play store') ||
      text.contains('play_store') || text.contains('play_services')) {
    return CheckIssue.playServices;
  }
  if (text.contains('timeout') || text.contains('timed out')) return CheckIssue.timeout;
  if (text.contains('network') || text.contains('unknownhost') ||
      text.contains('socket') || text.contains('offline')) return CheckIssue.network;
  if (text.contains('403') || text.contains('attestation failed') ||
      text.contains('permission-denied')) return CheckIssue.denied;
  if (text.contains('integrity')) return CheckIssue.integrity;
  return CheckIssue.sdk;
}

bool get mobileAttestation => !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

final _reported = <String>{};
void recordCheckIssue(CheckStage stage, CheckIssue issue) {
  if (!mobileAttestation) return;
  final event = 'AppCheck.${stage.name}.${issue.name}';
  if (!_reported.add(event)) return;
  debugPrint(event);
  if (!kDebugMode) unawaited(_record(event, StackTrace.current));
}

Future<void> _record(String event, StackTrace stack) async {
  try {
    await FirebaseCrashlytics.instance.recordError(event, stack, reason: event);
  } catch (_) {
    // A diagnostic must never interfere with a request.
  }
}

Future<void> _install() => FirebaseAppCheck.instance.activate(
  providerAndroid: kDebugMode
      ? const AndroidDebugProvider()
      : const AndroidPlayIntegrityProvider(),
  providerApple: kDebugMode
      ? const AppleDebugProvider()
      : const AppleAppAttestWithDeviceCheckFallbackProvider(),
);

final appAttestation = AppAttestation(
  install: _install,
  read: (force) => FirebaseAppCheck.instance.getToken(force),
);

/// Only coalesce in-flight work. The native Firebase SDK owns token storage.
class AppAttestation {
  AppAttestation({
    required this.install,
    required this.read,
    this.report = recordCheckIssue,
    this.wait = const Duration(seconds: 20),
    this.cooldown = const Duration(seconds: 30),
  });

  final Future<void> Function() install;
  final Future<String?> Function(bool) read;
  final void Function(CheckStage, CheckIssue) report;
  final Duration wait;
  final Duration cooldown;
  Future<bool>? _installing;
  Future<String?>? _pending;
  Future<String?>? _refresh;
  bool _ready = false;
  DateTime? _retryAfter;

  Future<bool> activate() async {
    if (_ready) return true;
    return _installing ??= _activate().whenComplete(() => _installing = null);
  }

  Future<bool> _activate() async {
    try {
      await install().timeout(wait);
      _ready = true;
      return true;
    } catch (error) {
      report(CheckStage.activate, classifyCheckError(error));
      return false;
    }
  }

  Future<String?> token({bool force = false}) {
    if (_refresh != null) return _refresh!;
    if (_retryAfter?.isAfter(DateTime.now()) == true) return Future.value(null);
    if (force) {
      return _refresh ??= _obtain(true).whenComplete(() => _refresh = null);
    }
    return _pending ??= _obtain(false).whenComplete(() => _pending = null);
  }

  Future<String?> _obtain(bool force) async {
    if (!await activate()) return null;
    CheckIssue issue;
    try {
      final value = await read(force).timeout(wait);
      if (value != null && value.trim().isNotEmpty) {
        _retryAfter = null;
        return value;
      }
      issue = CheckIssue.empty;
    } catch (error) {
      issue = classifyCheckError(error);
    }
    report(force ? CheckStage.refresh : CheckStage.read, issue);
    if (issue == CheckIssue.providerMissing) _ready = false;
    if (issue == CheckIssue.throttled || issue == CheckIssue.denied ||
        issue == CheckIssue.notRegistered || issue == CheckIssue.playServices) {
      _retryAfter = DateTime.now().add(cooldown);
      return null;
    }
    if (force) return null;
    // Retry before sending any application payload, never replay a paid turn.
    return token(force: true);
  }
}
