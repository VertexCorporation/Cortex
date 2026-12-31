import 'package:cortex/analytics/journey.dart';
import 'package:cortex/main.dart' show navigatorKey;
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/notifications/extrovert/service.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
// lib/chat/services/send/notify.dart

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cortex/system/replies.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cortex/chat/services/storage.dart';
import 'package:cortex/l10n/app_localizations.dart';

/// Handles background notification dispatch when asynchronous chat tasks complete.
class BackgroundNotifier {
  /// Gets the conversation title for the notification.
  static Future<String> getChatTitle(String convId) async {
    try {
      final db = await ChatStorageService.getConversationTitle(convId);
      return db ?? 'Chat';
    } catch (_) {
      return 'Chat';
    }
  }

  /// Sends a local push notification when a background chat finishes.
  static Future<void> sendCompletionNotification({
    required String? owner,
    required String convId,
    required String chatTitle,
    required AppLocalizations localizations,
  }) async {
    try {
      if (owner == null || FirebaseAuth.instance.currentUser?.uid != owner) {
        return;
      }
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        final context = navigatorKey.currentContext;
        if (context == null) return;
        final service = context.read<ExtrovertNotificationService>();
        context.read<IntrovertNotificationService>().showNotification(
          message: '$chatTitle\n${localizations.backgroundChatNotificationTitle}',
          onTap: () {
            if (FirebaseAuth.instance.currentUser?.uid == owner) {
              service.openChatNotice(convId);
            }
          },
        );
        return;
      }
      final ticket = await ChatReplies.issue(owner, convId);
      final plugin = FlutterLocalNotificationsPlugin();

      final title = chatTitle;
      final body = localizations.backgroundChatNotificationTitle;

      final androidDetails = AndroidNotificationDetails(
        'background_chat',
        'Background Chats',
        channelDescription:
            'Notifications when background chats finish generating.',
        importance: Importance.high,
        priority: Priority.high,
        actions: [
          AndroidNotificationAction(
            ChatReplies.action,
            localizations.chatNotificationReply,
            showsUserInterface: true,
            semanticAction: SemanticAction.reply,
            inputs: [
              AndroidNotificationActionInput(label: localizations.messageHint),
            ],
          ),
        ],
      );

      final platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(
          categoryIdentifier: ChatReplies.category,
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await plugin.show(
        DateTime.now().millisecondsSinceEpoch.toSigned(31),
        title,
        body,
        platformDetails,
        payload: jsonEncode({
          'type': 'background_chat',
          'screen': 'chat',
          'ticket': ticket,
          'conversation_id': convId,
        }),
      );
      journeyEvent('notice_submitted', {'source': 'answer'});
    } catch (e) {
      journeyEvent('notice_schedule_failed', {'source': 'answer'});
      debugPrint(
        '[BackgroundNotifier] Failed to send background notification: $e',
      );
    }
  }
}
