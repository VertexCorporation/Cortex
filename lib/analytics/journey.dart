import 'package:uuid/uuid.dart';
import 'service.dart';

typedef JourneySink = void Function(String, Map<String, Object>);

void journeyEvent(String name, [Map<String, Object> data = const {}]) {
  try {
    AnalyticsService().logEvent(name: name, parameters: data).ignore();
  } catch (_) {
    // No Firebase in some tests. Telemetry must never affect a turn.
  }
}

class TurnJourney {
  final JourneySink emit;
  final String kind;
  final bool enabled;
  final bool attached;
  final _time = Stopwatch()..start();
  final _id = const Uuid().v4();
  String route = 'pending';
  bool sent = false;
  bool started = false;
  bool closed = false;
  bool succeeded = false;
  int attempts = 0;

  TurnJourney(this.kind, this.attached, {this.enabled = true, this.emit = journeyEvent}) {
    _log('send_requested');
  }

  void _log(String name, [String? reason]) {
    if (!enabled) return;
    emit(name, {
      'attempt_id': _id,
      'turn_kind': kind,
      'route': route,
      'has_attachment': attached ? 1 : 0,
      'elapsed_ms': _time.elapsedMilliseconds,
      'attempt_count': attempts,
      if (reason != null) 'reason': reason,
    });
  }

  void dispatch(String lane) {
    if (closed) return;
    route = lane;
    attempts++;
    _log(sent ? 'request_retried' : 'message_dispatched');
    sent = true;
  }

  void chunk() {
    if (started || closed || !sent) return;
    started = true;
    _log('response_started');
  }

  void finish(String outcome, [String? reason]) {
    if (closed) return;
    closed = true;
    succeeded = outcome == 'successful_answer';
    _log(outcome, reason);
  }
}
