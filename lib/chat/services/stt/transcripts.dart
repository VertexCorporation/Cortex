import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Provider frames are decoded independently of socket and recorder state.
abstract final class SpeechTranscripts {
  /// Deepgram wraps transcripts in a Results envelope; anything else on the
  /// socket (metadata, keep-alives) is not a transcript.
  static SttResult? parseDeepgramTranscript(
    String raw, {
    void Function(String? msgCode, Object? detail)? onProviderError,
  }) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      // Deepgram reports a rejected request as a message on the open socket
      // rather than by refusing the upgrade — a bad model or an unsupported
      // language arrives here, not at connect time. Dropping everything that
      // is not a transcript would turn that into silence with no explanation.
      final type = decoded['type'];
      if (type == 'Error' || decoded['err_code'] != null) {
        // The `msg_code` (e.g. NET-0002) is what the close classification
        // needs; the close frame itself often does not repeat it.
        final msgCode = decoded['msg_code'];
        onProviderError?.call(
          msgCode is String ? msgCode : null,
          decoded['err_msg'] ?? decoded['description'] ?? raw,
        );
        return null;
      }

      if (type != 'Results') return null;

      final speechFinal = decoded['speech_final'] == true;
      final alternatives =
          decoded['channel']?['alternatives'] as List<dynamic>?;
      if (alternatives == null || alternatives.isEmpty) {
        return speechFinal
            ? SttResult(
                '',
                isFinal: decoded['is_final'] == true,
                isEndOfTurn: true,
              )
            : null;
      }

      final transcript = alternatives.first?['transcript'];
      if (transcript is! String || transcript.trim().isEmpty) {
        return speechFinal
            ? SttResult(
                '',
                isFinal: decoded['is_final'] == true,
                isEndOfTurn: true,
              )
            : null;
      }

      // The alternative's own confidence, when the provider reports one —
      // barge-in gates on it.
      final confidence = alternatives.first?['confidence'];
      return SttResult(
        transcript.trim(),
        isFinal: decoded['is_final'] == true,
        isEndOfTurn: speechFinal,
        confidence: confidence is num ? confidence.toDouble() : null,
        language: decoded['language'] is String
            ? decoded['language'] as String
            : decoded['detected_language'] is String
            ? decoded['detected_language'] as String
            : null,
      );
    } catch (e) {
      debugPrint("[RemoteStt] Could not parse message");
      return null;
    }
  }

  static SttResult? parseAssemblyTranscript(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['type'] != 'Turn') {
        return null;
      }

      final transcript = decoded['transcript'];
      if (transcript is! String || transcript.trim().isEmpty) return null;

      // AssemblyAI publishes a turn-level confidence; missing means unknown
      // (never zero) for the barge-in gate.
      final confidence = decoded['confidence'];
      return SttResult(
        transcript.trim(),
        isFinal: decoded['end_of_turn'] == true,
        isEndOfTurn: decoded['end_of_turn'] == true,
        confidence: confidence is num ? confidence.toDouble() : null,
        language: decoded['language'] is String
            ? decoded['language'] as String
            : null,
      );
    } catch (e) {
      debugPrint("[RemoteStt] Could not parse AssemblyAI message");
      return null;
    }
  }

  static SttResult? parseElevenLabsTranscript(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final type = decoded['message_type'] ?? decoded['type'];
      final text = decoded['text'] ?? decoded['transcript'];
      if (text is! String || text.trim().isEmpty) return null;
      final finalResult =
          type == 'committed_transcript' ||
          type == 'committed_transcript_with_timestamps' ||
          decoded['is_final'] == true;
      final confidence = decoded['confidence'];
      return SttResult(
        text.trim(),
        isFinal: finalResult,
        isEndOfTurn: finalResult,
        confidence: confidence is num ? confidence.toDouble() : null,
        language: decoded['language_code'] is String
            ? decoded['language_code'] as String
            : decoded['language'] is String
            ? decoded['language'] as String
            : null,
      );
    } catch (error) {
      debugPrint('[RemoteStt] Could not parse ElevenLabs message');
      return null;
    }
  }
}
