import 'package:cortex/settings/preferences.dart';
// main.dart
//
// Entry point and global bootstrapping for Cortex.
// - Initializes Firebase, Crashlytics, messaging, time zones, and orientation.
// - Performs a lightweight bootstrap (onboarding state, initial auth state, theme).
// - Wires up all core, settings, chat and library providers.
// - Hosts the root [Cortex] widget and [AppLifecycleManager].
//

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/app.dart';
import 'package:cortex/crash_report.dart';
import 'package:cortex/device_orientation.dart';
import 'package:cortex/screen.dart';
import 'package:cortex/server/credits.dart';
import 'package:cortex/server/user.dart';
import 'package:cortex/settings/providers/actions.dart';
import 'package:cortex/settings/providers/general.dart';
import 'package:cortex/settings/services/auth.dart';
import 'package:cortex/settings/services/profile.dart';
import 'package:dio/dio.dart';
import 'package:cortex/network/fulcrum_http.dart';
import 'package:dio_smart_retry/dio_smart_retry.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:cortex/startup/splash.dart';

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_widget/home_widget.dart'
    if (dart.library.html) 'package:cortex/platform/home_widget_stub.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart' show databaseFactoryFfiWeb;

import 'axon/inbox/logic/general.dart';
import 'arts/provider.dart';
import 'roleplay/provider.dart';

import 'package:cortex/rag/storage.dart';
import 'package:cortex/rag/ingestion.dart';
import 'package:cortex/rag/retrieval.dart';
import 'package:cortex/rag/injector.dart';
import 'package:cortex/rag/chat.dart';
import 'package:cortex/rag/provider.dart';

import 'chat/providers/conversation.dart';
import 'chat/providers/input.dart';
import 'chat/providers/session.dart';
import 'chat/providers/memory.dart';
import 'chat/services/api.dart';
import 'chat/services/context.dart';
import 'chat/services/database.dart';
import 'chat/services/offline.dart';
import 'chat/services/read.dart';
import 'chat/services/voice_catalog.dart';
import 'chat/services/regenerate.dart';
import 'chat/services/response.dart';
import 'chat/services/scroll.dart';
import 'chat/services/select.dart';
import 'chat/services/send.dart';
import 'chat/services/background.dart';
import 'chat/services/speech.dart';
import 'chat/services/stop.dart';
import 'chat/services/voice.dart';
import 'funds/backend.dart';
import 'initialization.dart';
import 'internet.dart';
import 'language.dart';
import 'library/backend/data/repository.dart';
import 'library/backend/data/service.dart';
import 'library/backend/data/image.dart';
import 'library/backend/download/download.dart';
import 'library/providers/catalog.dart';
import 'library/providers/local.dart';
import 'lifecycle.dart';
import 'sheet_motion.dart';
import 'login/welcome_account.dart';
import 'news/service.dart';
import 'notifications/extrovert.dart';
import 'notifications/introvert.dart';
import 'theme.dart';
import 'sync/controller.dart';
import 'chat/services/tools.dart';

part 'main/bootstrap.dart';
part 'main/gatekeeper.dart';
part 'main/providers.dart';

/// Global keys used across the app.
///
/// [mainScreenKey] lets services (like [AppLifecycleManager]) trigger
/// actions on the main screen (e.g., start a new conversation).
final GlobalKey<MainScreenState> mainScreenKey = GlobalKey<MainScreenState>();

/// Global navigator key to allow navigation from services without BuildContext.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// FlutterDownloader callback entry point.
/// This must be a top-level function and annotated with `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
void downloadCallback(String id, int status, int progress) {
  final SendPort? sendPort = IsolateNameServer.lookupPortByName(
    'downloader_send_port',
  );
  sendPort?.send(<dynamic>[id, status, progress]);
}

/// Simple provider to track the currently selected bottom navigation tab.
class TabProvider with ChangeNotifier {
  int _selectedIndex = 0;

  int get selectedIndex => _selectedIndex;

  void setSelectedIndex(int index) {
    if (_selectedIndex == index) return;
    _selectedIndex = index;
    notifyListeners();
  }
}

/// Application entry point.
///
/// Keeps the main setup ultra-light:
/// - Ensures widgets binding
/// - Lets the OS release its static launch screen on the first Flutter frame
/// - Defers bootstrap until after the first animated splash frames are due
/// - Boots the [AppGatekeeper], which does the heavy lifting via a FutureBuilder.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppColors.currentTheme = ThemeProvider.resolve('system');

  // PERFORMANCE: a large number of unguarded debugPrint calls in hot paths
  // ship console I/O in release builds, where it costs frame time (visible
  // on web) with zero dev value. Silence them in release only — debug and
  // profile keep full logging.
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Web: sqflite runs through the ffi-web factory (IndexedDB-backed). Set it
  // once before any database is opened; the rest of the sqflite code is
  // unchanged (see the sqflite_common_ffi_web docs).
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  // PERFORMANCE: Highly restrictive image caching for 1GB RAM devices.
  // We limit the cache to 50 images or 30MB, whichever comes first, to prevent OOM errors.
  PaintingBinding.instance.imageCache.maximumSize = 50;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 30 * 1024 * 1024;
  _tuneImageCacheForDevice();

  runApp(const AppGatekeeper());
}

/// Relaxes the image cache on capable hardware so gallery/library browsing
/// does not thrash the 50-entry/30MB ceiling (constant evictions + decodes
/// are felt as scroll stutter). Runs after the safe defaults above, keeps
/// the restrictive setting on low-RAM devices, and is best-effort: any
/// channel failure leaves the defaults in place.
Future<void> _tuneImageCacheForDevice() async {
  int ramMB = kIsWeb ? 4096 : 1024;
  if (!kIsWeb) {
    try {
      ramMB = await const MethodChannel('com.vertex.cortex/memory')
              .invokeMethod<int>('getDeviceMemory') ??
          1024;
    } catch (_) {
      // Channel unavailable (desktop/test): assume the safe low default.
    }
  }

  final cache = PaintingBinding.instance.imageCache;
  if (ramMB >= 6000) {
    cache.maximumSize = 1000;
    cache.maximumSizeBytes = 200 * 1024 * 1024;
  } else if (ramMB >= 3000) {
    cache.maximumSize = 500;
    cache.maximumSizeBytes = 100 * 1024 * 1024;
  } else if (ramMB >= 2000) {
    cache.maximumSize = 200;
    cache.maximumSizeBytes = 60 * 1024 * 1024;
  }
  // Below 2GB: keep the 1GB-device defaults set above.
}
