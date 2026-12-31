import 'package:cortex/sheet.dart';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../tasks/service.dart';
import 'extrovert/service.dart';
import 'call_policy.dart';

bool inQuietHours(int now, int start, int end) => start < end
    ? now >= start && now < end
    : start > end && (now >= start || now < end);

class NoticePolicy {
  final Map<String, dynamic> data;
  NoticePolicy(this.data);
  static Future<NoticePolicy> read(String? uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return NoticePolicy(jsonDecode(prefs.getString('notice.v1.$uid') ?? '{}'));
  }

  bool permits(DateTime time, {bool task = false}) {
    final t = time.toLocal();
    return data['push'] != false &&
        (!task || data['tasks'] != false) &&
        !(data['quiet'] == true &&
            inQuietHours(
              t.hour * 60 + t.minute,
              data['start'] ?? 1380,
              data['end'] ?? 480,
            ));
  }
}

class NoticePanel extends StatefulWidget {
  const NoticePanel(this.service, {super.key});
  final ExtrovertNotificationService service;
  @override
  State<NoticePanel> createState() => _NoticePanelState();
}

class _NoticePanelState extends State<NoticePanel> {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  CallPolicy? calls;
  Map<String, dynamic>? values;
  bool busy = false, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final local = (await NoticePolicy.read(uid)).data;
      if (uid != null) {
        calls = CallPolicy(await SharedPreferences.getInstance(), uid!);
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .get();
          final remote = doc.data()?['notificationPreferences'];
          if (remote is Map && FirebaseAuth.instance.currentUser?.uid == uid) {
            local.addAll(Map<String, dynamic>.from(remote));
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('notice.v1.$uid', jsonEncode(local));
          }
        } catch (_) {
          if (local.isEmpty) rethrow;
        }
      }
      if (mounted) setState(() => values = local);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> configureCalls(bool enabled) async {
    if (busy || FirebaseAuth.instance.currentUser?.uid != uid) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      failed = !await calls!.configure(enabled, DateTime.now());
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(String key, dynamic value) async {
    if (busy || uid == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final next = {
        ...values!,
        key: value,
        'offset': DateTime.now().timeZoneOffset.inMinutes,
      };
      if (key == 'push' && value == true) {
        await widget.service.requestPermission();
        if (!await widget.service.pushAuthorized) {
          throw StateError('Permission denied');
        }
      }
      final prefs = await SharedPreferences.getInstance();
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'notificationPreferences': next,
      }, SetOptions(merge: true));
      await prefs.setString('notice.v1.$uid', jsonEncode(next));
      values = next;
      if (key == 'push' || key == 'quiet' || key == 'start' || key == 'end') {
        for (final id in [1, 2, 3]) {
          await widget.service.cancelTaskReminder(id);
        }
      }
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;
      final service = TaskService();
      final tasks = await service.load();
      if (uid != FirebaseAuth.instance.currentUser?.uid) return;
      if (key == 'email' || next['email'] == true) {
        try {
          await service.syncMail(tasks, clear: next['email'] != true);
        } catch (_) {
          failed = true;
        }
      }
      for (final task in tasks) {
        if (uid != FirebaseAuth.instance.currentUser?.uid) return;
        final id = task.notificationId, due = task.dueAt;
        if (id == null ||
            due == null ||
            task.isDone ||
            !due.isAfter(DateTime.now())) {
          continue;
        }
        await widget.service.cancelTaskReminder(id);
        if (uid != FirebaseAuth.instance.currentUser?.uid) return;
        if (NoticePolicy(next).permits(due, task: true)) {
          await widget.service.scheduleTaskReminder(
            notificationId: id,
            title: task.title,
            reviewId: task.id.startsWith('review-') ? task.id : null,
            scheduledAt: due,
          );
        }
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final v = values;
    Widget time(String key, int fallback) {
      final int n = v?[key] ?? fallback;
      final t = TimeOfDay(hour: n ~/ 60, minute: n % 60);
      return TextButton(
        onPressed: () async {
          final r = await showTimePicker(context: context, initialTime: t);
          if (r != null && mounted) await change(key, r.hour * 60 + r.minute);
        },
        child: Text(t.format(context)),
      );
    }

    return AbsorbPointer(
      absorbing: busy,
      child: Column(
        children: [
          SheetBusy(busy || v == null && !failed),
          if (failed) Text(l.requestFailed),
          if (v != null) ...[
            for (final (key, label) in [
              ('push', l.noticePrefs),
              ('tasks', l.tasksTitle),
              ('email', l.mailNotice),
              ('quiet', l.quietTime),
            ])
              SwitchListTile(
                title: Text(label),
                value: v[key] ?? (key == 'push' || key == 'tasks'),
                onChanged: (x) => change(key, x),
              ),
            if (calls != null)
              SwitchListTile(
                title: Text(l.cortexCalls),
                subtitle: Text(l.cortexCallsHint),
                value: calls!.enabled,
                onChanged: configureCalls,
              ),
            if (v['email'] == true &&
                FirebaseAuth.instance.currentUser?.emailVerified != true)
              Text(l.verifyYourEmail),
            if (v['quiet'] == true) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  time('start', 1380),
                  const Text('–'),
                  time('end', 480),
                ],
              ),
              Text(l.quietHint),
            ],
          ],
        ],
      ),
    );
  }
}
