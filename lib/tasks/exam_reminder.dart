import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:cortex/analytics/journey.dart';
import 'package:cortex/notifications/introvert.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/notifications/extrovert/service.dart';
import 'package:cortex/tasks/service.dart';
import 'package:cortex/tasks/task.dart';
import 'package:flutter/material.dart';
import 'capacity.dart';
import 'package:provider/provider.dart';

/// Contextual, opt-in follow-up suggestions based on an upcoming commitment.
/// The app proposes a time; it never schedules a reminder without a tap.
class ExamReminderSuggestion {
  ExamReminderSuggestion._();

  static final RegExp _explicitReminder = RegExp(
    r'\b(remind me|remember to|don.t let me forget|i need to|i have to|i must|hatırlat|hatirlat|unutmayayım|unutmayalim|yapmam gerek|gitmem gerekiyor)',
    caseSensitive: false,
  );
  static final RegExp _futureContext = RegExp(
    r'\b(today|tonight|tomorrow|this evening|this morning|next week|next month|monday|tuesday|wednesday|thursday|friday|saturday|sunday|bugün|bu akşam|bu aksam|akşam|aksam|sabah|yarın|yarin|haftaya|gelecek ay|pazartesi|salı|sali|çarşamba|carsamba|perşembe|persembe|cuma|cumartesi|pazar)\b',
    caseSensitive: false,
  );
  static final RegExp _commitment = RegExp(
    r'\b(meeting|appointment|interview|exam|test|presentation|deadline|due|flight|trip|class|doctor|dentist|call|submit|project|toplantı|toplanti|randevu|görüşme|gorusme|sınav|sinav|sunum|teslim|uçuş|ucus|seyahat|ders|doktor|dişçi|disci|ara|arayacağım|arayacagim|ödev|odev|proje|iş görüşmesi|is gorusmesi)',
    caseSensitive: false,
  );

  static bool matches(String message) {
    final text = message.trim();
    if (text.isEmpty) return false;
    return _explicitReminder.hasMatch(text) ||
        (_futureContext.hasMatch(text) && _commitment.hasMatch(text));
  }

  /// Returns a reasonable upcoming time from explicit wording, defaulting to
  /// 9am tomorrow when the user asked for a reminder without a time.
  static DateTime suggestedTime(String message, {DateTime? now}) {
    final current = now ?? DateTime.now();
    var day = DateTime(current.year, current.month, current.day);
    final text = message.toLowerCase();

    if (RegExp(r'\b(tomorrow|yarın|yarin)\b').hasMatch(text)) {
      day = day.add(const Duration(days: 1));
    } else if (RegExp(r'\b(next month|gelecek ay)\b').hasMatch(text)) {
      day = DateTime(current.year, current.month + 1, current.day);
    } else if (RegExp(r'\b(next week|haftaya)\b').hasMatch(text)) {
      day = day.add(const Duration(days: 7));
    } else {
      const weekdays = <String, int>{
        'monday': DateTime.monday,
        'pazartesi': DateTime.monday,
        'tuesday': DateTime.tuesday,
        'salı': DateTime.tuesday,
        'sali': DateTime.tuesday,
        'wednesday': DateTime.wednesday,
        'çarşamba': DateTime.wednesday,
        'carsamba': DateTime.wednesday,
        'thursday': DateTime.thursday,
        'perşembe': DateTime.thursday,
        'persembe': DateTime.thursday,
        'friday': DateTime.friday,
        'cuma': DateTime.friday,
        'saturday': DateTime.saturday,
        'cumartesi': DateTime.saturday,
        'sunday': DateTime.sunday,
        'pazar': DateTime.sunday,
      };
      for (final entry in weekdays.entries) {
        if (RegExp('\\b${entry.key}\\b').hasMatch(text)) {
          var daysAhead = (entry.value - current.weekday) % 7;
          if (daysAhead == 0) daysAhead = 7;
          day = day.add(Duration(days: daysAhead));
          break;
        }
      }
    }

    var hour = 9;
    var minute = 0;
    if (RegExp(r'\b(tonight|bu akşam|bu aksam|akşam|aksam)\b').hasMatch(text)) {
      hour = 19;
    } else if (RegExp(r'\b(this morning|sabah)\b').hasMatch(text)) {
      hour = 9;
    } else if (RegExp(r'\b(afternoon|öğleden sonra|ogleden sonra)\b')
        .hasMatch(text)) {
      hour = 14;
    }

    final time = RegExp(r'\b(?:at|saat)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b')
        .firstMatch(text);
    if (time != null) {
      hour = int.parse(time.group(1)!);
      minute = int.tryParse(time.group(2) ?? '') ?? 0;
      if (time.group(3) == 'pm' && hour < 12) hour += 12;
      if (time.group(3) == 'am' && hour == 12) hour = 0;
      if (hour > 23 || minute > 59) {
        hour = 9;
        minute = 0;
      }
    }

    var result = DateTime(day.year, day.month, day.day, hour, minute);
    if (!result.isAfter(current)) {
      result = DateTime(day.year, day.month, day.day)
          .add(const Duration(days: 1))
          .add(Duration(hours: hour, minutes: minute));
    }
    return result;
  }

  static bool isStudyRequest(String text) => RegExp(
    r'(beni test et|konusunda test et|soru hazırla|soru hazirla|çalışma planı|konu anlatımı|quiz me|practice questions|study plan)',
    caseSensitive: false,
  ).hasMatch(text);

  static DateTime nextReview(DateTime now) =>
      DateTime(now.year, now.month, now.day + 1, 18);

  static DateTime? _lastStudyOffer;

  static void offer(BuildContext context, String message, {bool study = false}) {
    if (!context.mounted) return;
    final review = !matches(message);
    final now = DateTime.now();
    if (review) {
      if (!study || !isStudyRequest(message) ||
          DateUtils.isSameDay(_lastStudyOffer, now)) return;
      _lastStudyOffer = now;
    }
    final l10n = AppLocalizations.of(context)!;
    final scheduledAt = review ? nextReview(now) : suggestedTime(message);
    final local = Localizations.localeOf(context).languageCode;
    final timeLabel = MaterialLocalizations.of(context)
        .formatMediumDate(scheduledAt);
    final clockLabel = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(scheduledAt));
    final reviewText = local == 'tr'
        ? 'Kısa bir tekrar yapalım mı? Dünkü konuyu tek cümleyle nasıl anlatırdın?'
        : 'Ready for a quick review? How would you explain yesterday’s topic in one sentence?';
    final suggestion = review
        ? (local == 'tr' ? 'Yarın saat $clockLabel’de yeni bir sohbette sana tekrar sorusu göndereyim mi?'
            : 'Send you a review question in a new chat tomorrow at $clockLabel?')
        : local == 'tr'
        ? '$timeLabel saat $clockLabel için hatırlatma kurayım mı?'
        : 'Want me to remind you on $timeLabel at $clockLabel?';

    journeyEvent('reminder_offered');
    IntrovertNotificationService.show(
      context,
      suggestion,
      type: review ? NotificationType.review : NotificationType.neutral,
      label: review ? (local == 'tr' ? 'Gönder' : 'Send') : l10n.examReminderAction,
      onPressed: () => _schedule(context, review ? reviewText : message, scheduledAt, review),
    );
  }

  static Future<void> _schedule(
    BuildContext context,
    String message,
    DateTime reminder,
    bool review,
  ) async {
    if (!context.mounted || !reminder.isAfter(DateTime.now())) return;
    final l10n = AppLocalizations.of(context)!;
    journeyEvent('reminder_accepted');
    final owner = FirebaseAuth.instance.currentUser?.uid;
    if (review && owner == null) return;
    final taskId = review ? 'review-${const Uuid().v4()}' :
        DateTime.now().microsecondsSinceEpoch.toString();
    final taskService = TaskService();
    final tasks = await taskService.load();
    if (!context.mounted || !allowNewTask(context, tasks)) return;
    final title = _taskTitle(message);
    final notifications = context.read<ExtrovertNotificationService>();
    int? notificationId;
    var reminderMayBeDelayed = false;
    try {
      if (await notifications.requestTaskReminderPermission()) {
        notificationId = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;
        final scheduled = await notifications.scheduleTaskReminder(
          notificationId: notificationId,
          title: review ? message : l10n.examReminderNotification,
          scheduledAt: reminder,
          reviewId: review ? taskId : null,
        );
        if (!scheduled) {
          notificationId = null;
        } else {
          reminderMayBeDelayed = !notifications.canScheduleExactTaskReminders;
        }
      }
    } catch (_) {
      notificationId = null;
    }

    journeyEvent(notificationId == null ? 'reminder_unscheduled' : 'reminder_scheduled');
    if (FirebaseAuth.instance.currentUser?.uid != owner) {
      if (notificationId != null) await notifications.cancelTaskReminder(notificationId);
      return;
    }
    tasks.insert(
      0,
      CortexTask(
        id: taskId,
        title: title,
        dueAt: reminder,
        notificationId: notificationId,
      ),
    );
    await taskService.save(tasks);
    if (review) notifications.refreshReviews().ignore();
    if (context.mounted && notificationId == null) {
      IntrovertNotificationService.show(
        context,
        l10n.taskReminderPermissionNeeded,
        type: NotificationType.warning,
      );
    } else if (context.mounted && reminderMayBeDelayed) {
      IntrovertNotificationService.show(
        context,
        l10n.taskReminderMayBeDelayed,
        type: NotificationType.warning,
      );
    }
  }

  static String _taskTitle(String message) {
    final compact = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    return compact.length <= 72 ? compact : '${compact.substring(0, 69)}…';
  }
}
