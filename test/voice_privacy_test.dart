import 'package:cortex/chat/services/voice_turns.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Voice diagnostics omit both live and stale transcripts', () {
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    addTearDown(() => debugPrint = original);
    final tracker = VoiceTurnTracker()..beginSession(1);
    final id = tracker.beginTurn();
    const transcript = 'private-transcript-71268';
    tracker.ingest(turnId: id, raw: transcript);
    expect(tracker.commit(), transcript);
    tracker.beginTurn();
    tracker.ingest(turnId: id, raw: transcript);
    expect(logs, isNotEmpty);
    expect(logs.join(), isNot(contains(transcript)));
  });
}
