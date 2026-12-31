import 'dart:async';
import 'package:cortex/tasks/task.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/analytics/journey.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/system/actions.dart';
import 'package:cortex/system/replies.dart';
import '../preferences.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:battery_plus/battery_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as timezone;
import 'package:timezone/data/latest.dart' as data;

import 'package:cortex/axon/inbox/logic/general.dart';
import 'package:cortex/axon/inbox/logic/manager.dart';
import 'package:cortex/language.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/library/backend/data/service.dart';
import 'package:cortex/maintenance.dart';
import 'package:cortex/funds/funds.dart';

import 'package:cortex/security/notification_token.dart';

part 'localization.dart';
part 'handlers.dart';
part 'scheduler.dart';
part 'token.dart';
part 'interaction.dart';
part 'reviews.dart';

class ExtrovertNotificationService {
  final GlobalKey<NavigatorState> navigatorKey;
  final GlobalKey? mainScreenKey;
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  late AndroidNotificationChannel _fcmChannel;
  late AndroidNotificationChannel _engagementChannel;
  late AndroidNotificationChannel _greetingsChannel;

  bool _revoking = false;
  bool _listening = false;
  Timer? _reviewTimer;
  bool _planningEngagement = false;
  Future<bool> get pushAuthorized async =>
      _hasNotificationPermission(await _fcm.getNotificationSettings());
  bool _isInitialized = false;
  Future<void>? _initFuture;
  bool _isRequestingPermission = false;

  ExtrovertNotificationService({
    required this.navigatorKey,
    this.mainScreenKey,
  });

  /// Initializes the entire notification system. This method is self-contained
  /// and can be called early in the app lifecycle without needing a BuildContext.
  Future<void> initialize() async {
    if (_isInitialized) return;
    if (_initFuture != null) {
      await _initFuture;
      return;
    }

    _initFuture = _performInitialization();
    try {
      await _initFuture;
      _isInitialized = true;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> _performInitialization() async {
    try {
      data.initializeTimeZones();

      try {
        final _ = timezone.local;
      } catch (e) {
        debugPrint(
          "[ExtrovertNotificationService] Timezone local not set. Defaulting to UTC to prevent crash.",
        );
        timezone.setLocalLocation(timezone.getLocation('UTC'));
      }
    } catch (e) {
      debugPrint(
        "[ExtrovertNotificationService] Error initializing timezones: $e",
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final savedLocaleCode = prefs.getString('language_code');
    final locale = savedLocaleCode != null
        ? Locale(savedLocaleCode)
        : Locale(Platform.localeName.split('_').first);
    final l10n = await AppLocalizations.delegate.load(locale);

    _fcmChannel = AndroidNotificationChannel(
      'cortex_notifications',
      l10n.channelFcmName,
      description: l10n.channelFcmDescription,
      importance: Importance.max,
    );
    _engagementChannel = AndroidNotificationChannel(
      'engagement',
      l10n.channelEngagementName,
      description: l10n.channelEngagementDescription,
      importance: Importance.defaultImportance,
    );
    _greetingsChannel = AndroidNotificationChannel(
      'greetings',
      l10n.channelGreetingsName,
      description: l10n.channelGreetingsDescription,
      importance: Importance.defaultImportance,
    );

    await _initializeLocalNotifications(l10n);
    await _initializeFirebaseMessaging();

    debugPrint("[ExtrovertNotificationService] Initialization complete.");
  }

  /// Sets up Flutter Local Notifications, including channels and tap handlers.
  Future<void> _initializeLocalNotifications(AppLocalizations l10n) async {
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_fcmChannel);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_engagementChannel);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_greetingsChannel);
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'task_reminders',
            'Task reminders',
            description: 'Reminders for your Cortex tasks.',
            importance: Importance.high,
          ),
        );

    const AndroidInitializationSettings initSettingsAndroid =
        AndroidInitializationSettings('ic_notification');
    final DarwinInitializationSettings initSettingsIOS =
        DarwinInitializationSettings(
          notificationCategories: [
            DarwinNotificationCategory(ChatReplies.category, actions: [
              DarwinNotificationAction.text(
                ChatReplies.action, l10n.chatNotificationReply,
                buttonTitle: l10n.chatNotificationReply,
                placeholder: l10n.messageHint,
                options: const {
                  DarwinNotificationActionOption.foreground,
                  DarwinNotificationActionOption.authenticationRequired,
                },
              ),
            ]),
          ],
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    final InitializationSettings initSettings = InitializationSettings(
      android: initSettingsAndroid,
      iOS: initSettingsIOS,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true && response != null) {
      _onNotificationTapped(response);
    }
  }

  /// Requests notification permission only when the user enables a reminder.
  Future<bool> requestTaskReminderPermission() async {
    if (!_isInitialized) await initialize();
    final ios = await _localNotifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final macos = await _localNotifications
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final android = await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    final androidNotifications = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (Platform.isAndroid && android == true) {
      var canScheduleExactly =
          await androidNotifications?.canScheduleExactNotifications() ?? false;
      if (!canScheduleExactly) {
        await androidNotifications?.requestExactAlarmsPermission();
        canScheduleExactly =
            await androidNotifications?.canScheduleExactNotifications() ??
            false;
      }
      _canScheduleExactTaskReminders = canScheduleExactly;
    }
    final allowed = ios ?? macos ?? android ?? true;
    journeyEvent('notice_permission', {'source': 'task', 'allowed': allowed ? 1 : 0});
    if (allowed && (Platform.isAndroid || Platform.isIOS)) {
      syncTokenAfterLogin().ignore();
    }
    return allowed;
  }

  bool _canScheduleExactTaskReminders = false;
  bool get canScheduleExactTaskReminders =>
      !Platform.isAndroid || _canScheduleExactTaskReminders;

  Future<bool> canScheduleTaskReminderExactly() async {
    if (!Platform.isAndroid) return true;
    final allowed =
        await _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.canScheduleExactNotifications() ??
        false;
    _canScheduleExactTaskReminders = allowed;
    return allowed;
  }

  Future<bool> scheduleTaskReminder({
    required int notificationId,
    required String title,
    required DateTime scheduledAt,
    String? reviewId,
  }) async {
    if (!_isInitialized) await initialize();
    final uid = _auth.currentUser?.uid;
    if (!(await NoticePolicy.read(uid)).permits(scheduledAt, task: true) ||
        _auth.currentUser?.uid != uid ||
        !scheduledAt.isAfter(DateTime.now())) {
      return false;
    }
    final scheduled = timezone.TZDateTime.from(scheduledAt, timezone.local);
    await _localNotifications.zonedSchedule(
      notificationId,
      'Cortex',
      title,
      scheduled,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_reminders',
          'Task reminders',
          channelDescription: 'Reminders for your Cortex tasks.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode({'screen': 'tasks', if (reviewId != null) 'review_id': reviewId}),
      androidScheduleMode:
          Platform.isAndroid &&
              (await _localNotifications
                      .resolvePlatformSpecificImplementation<
                        AndroidFlutterLocalNotificationsPlugin
                      >()
                      ?.canScheduleExactNotifications() ??
                  false)
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    if (_auth.currentUser?.uid != uid) {
      await cancelTaskReminder(notificationId);
      return false;
    }
    return true;
  }

  Future<void> cancelTaskReminder(int notificationId) =>
      _localNotifications.cancel(notificationId);
}
