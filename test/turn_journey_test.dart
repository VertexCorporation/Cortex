import 'package:cortex/notifications/extrovert/service.dart';
import 'package:cortex/tasks/task.dart';
import 'package:cortex/analytics/journey.dart';
import 'package:cortex/tasks/exam_reminder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("review ids are scoped to active scheduled tasks", () {
    const id = "review-12345678-1234-4123-8123-123456789abc";
    final task = CortexTask(id: id, title: "Review", dueAt: DateTime(2027));
    expect(isReviewTask(task), isTrue);
    expect(isReviewTask(task.copyWith(isDone: true)), isFalse);
    expect(isReviewTask(CortexTask(id: "123", title: "Task", dueAt: DateTime(2027))), isFalse);
  });
  test('fallback is one journey and one terminal result', () {
    final names = <String>[];
    final ids = <Object>{};
    final journey = TurnJourney('new', true, emit: (name, data) {
      names.add(name);
      ids.add(data['attempt_id']!);
    });
    journey.dispatch('online');
    journey.dispatch('online');
    journey.chunk();
    journey.chunk();
    journey.finish('successful_answer');
    journey.finish('response_failed');
    expect(names, ['send_requested', 'message_dispatched', 'request_retried',
      'response_started', 'successful_answer']);
    expect(ids, hasLength(1));
  });

  test('a native invocation alone is never success', () {
    final events = <String>[];
    final journey = TurnJourney('new', false, emit: (n, _) => events.add(n));
    journey.dispatch('offline');
    expect(journey.closed, isFalse);
    journey.finish('response_cancelled');
    journey.chunk();
    journey.finish('successful_answer');
    expect(events.last, 'response_cancelled');
    expect(journey.succeeded, isFalse);
  });

  test('hidden turns do not affect the funnel', () {
    final j = TurnJourney('flow', false, enabled: false, emit: (n, _) => fail(n));
    j.dispatch('online');
    j.finish('successful_answer');
  });

  test('review follows the local calendar', () {
    expect(ExamReminderSuggestion.nextReview(DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 18));
    expect(ExamReminderSuggestion.isStudyRequest('beni test et'), isTrue);
    expect(ExamReminderSuggestion.isStudyRequest('Beni fotosentez konusunda test et'), isTrue);
    expect(ExamReminderSuggestion.isStudyRequest('merhaba'), isFalse);
  });
}
