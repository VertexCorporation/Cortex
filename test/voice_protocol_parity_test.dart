import 'package:cortex/chat/services/stt_remote.dart';
import 'package:cortex/chat/services/voice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all providers preserve finality, language and missing confidence', () {
    final responses = [
      RemoteSttService.parseDeepgramTranscript(
        '{"type":"Results","is_final":true,"speech_final":true,'
        '"detected_language":"tr","channel":{"alternatives":[{"transcript":" Işık "}]}}',
      ),
      RemoteSttService.parseAssemblyTranscript(
        '{"type":"Turn","end_of_turn":true,"transcript":" Işık ","language":"tr"}',
      ),
      RemoteSttService.parseElevenLabsTranscript(
        '{"message_type":"committed_transcript_with_timestamps","text":" Işık ","language_code":"tr"}',
      ),
    ];
    for (final response in responses) {
      expect(response?.text, 'Işık');
      expect(response?.isFinal, isTrue);
      expect(response?.isEndOfTurn, isTrue);
      expect(response?.language, 'tr');
      expect(response?.confidence, isNull);
    }
  });

  test('network error takes precedence over close code, delays remain bounded', () {
    final kind = SttCloseInfo.classify(
      provider: 'deepgram', closeCode: 1008, msgCode: 'NET-0002',
    );
    expect(kind, SttCloseClass.reconnectExtended);
    final info = SttCloseInfo(provider: 'deepgram', closeClass: kind);
    expect(VoiceService.reconnectDelayFor(info, 6), const Duration(seconds: 6));
    expect(VoiceService.windowRecycleDelaySeconds(10), 10);
    expect(VoiceService.windowRecycleDelaySeconds(11), 1);
  });

  test('an empty speech boundary ends a turn without adding words', () {
    final result = RemoteSttService.parseDeepgramTranscript(
      '{"type":"Results","speech_final":true}',
    );
    expect(result?.text, '');
    expect(result?.isFinal, isFalse);
    expect(result?.isEndOfTurn, isTrue);
  });
}
