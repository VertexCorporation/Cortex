part of 'service.dart';

bool isReviewTask(CortexTask task) =>
    !task.isDone && task.dueAt != null &&
    RegExp(r'^review-[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
        .hasMatch(task.id);

extension ReviewDelivery on ExtrovertNotificationService {
  // A notification payload is only a pointer. Consent and text come from
  // the current account's local task, never from an incoming intent.
  Future<void> refreshReviews({String? open}) async {
    try {
      if (open != null) {
        for (var i = 0; i < 40 && mainScreenKey?.currentState == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
      final owner = _auth.currentUser?.uid;
      if (owner == null) return;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cortex_tasks_v1_$owner') ?? '[]';
      final now = DateTime.now();
      DateTime? next;
      for (final item in jsonDecode(raw) as List) {
        final task = CortexTask.fromJson(item as Map<String, dynamic>);
        if (!isReviewTask(task)) continue;
        final due = task.dueAt!;
        if (due.isAfter(now)) {
          if (next == null || due.isBefore(next)) next = due;
          continue;
        }
        if (_auth.currentUser?.uid != owner) return;
        final id = task.id.substring(7);
        final key = 'review.delivered.$owner.$id';
        if (prefs.getBool(key) != true) {
          if (now.difference(due).inHours >= 24) continue;
          final tr = task.title.startsWith('Kısa');
          final created = await ChatStorageService.insertReview(owner, id,
              tr ? 'Günlük tekrar' : 'Daily review',
              tr ? 'Kısa bir tekrar yapalım mı? Dünkü konuyu tek cümleyle nasıl anlatırdın?'
                 : 'Ready for a quick review? How would you explain yesterday’s topic in one sentence?');
          await prefs.setBool(key, true);
          if (created) journeyEvent('review_chat_created');
        }
        if (task.id == open && _auth.currentUser?.uid == owner) {
          journeyEvent('review_chat_tapped');
          await _openChatFromNotification(id);
          return;
        }
      }
      if (open == null && owner == _auth.currentUser?.uid) {
        _reviewTimer?.cancel();
        if (next != null) {
          _reviewTimer = Timer(next.difference(DateTime.now()), () => refreshReviews().ignore());
        }
      }
    } catch (_) {
      journeyEvent('review_delivery_failed');
    }
  }
}
