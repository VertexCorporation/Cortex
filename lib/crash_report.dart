// lib/crash_report.dart
//
// Crashlytics bridge that is safe to call from the global error handlers.
//
// Crashlytics has no web implementation: without one, the plugin falls back
// to its method-channel platform, whose calls throw MissingPluginException on
// web. Because these calls run inside FlutterError.onError /
// PlatformDispatcher.onError, that failure would recursively re-enter the
// same handlers and wedge the app. On web we log locally instead of
// reporting; on io platforms behavior is identical to direct Crashlytics
// calls.

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

// Exception messages, UI diagnostics and breadcrumbs can contain actual chats,
// credentials or API responses. Retain the error class and stack only.
String diagnosticType(Object error) => error.runtimeType.toString();

Future<void> reportError(
  Object error,
  StackTrace? stack, {
  String? reason,
}) async {
  final type = diagnosticType(error);
  if (kIsWeb) {
    debugPrint('[CrashReport] $type');
    return;
  }
  try {
    const safeReasons = {
      'FalStatusListener',
      'AnonymousDeviceEntitlement',
      'AuthFlow_UnhandledFirebase',
      'AuthFlow_SystemError',
      'backgroundTask',
      'FlutterError',
    };
    await FirebaseCrashlytics.instance.recordError(
      type,
      stack,
      reason: safeReasons.contains(reason) ? reason : null,
    );
  } catch (_) {
    debugPrint('[CrashReport] recordError failed');
  }
}

void reportLog(String message) {
  if (kIsWeb) return;
  try {
    final event = message.startsWith('ModelCatalogSync failed:')
        ? 'ModelCatalogSync failed'
        : 'Cortex diagnostic event';
    FirebaseCrashlytics.instance.log(event).catchError((Object _) {});
  } catch (_) {
    debugPrint('[CrashReport] log failed');
  }
}

Future<void> reportFlutterError(FlutterErrorDetails details) =>
    reportError(details.exception, details.stack, reason: 'FlutterError');
