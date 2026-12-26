part of '../voice.dart';

extension _VoicePlayback on VoiceService {
  void _checkForSentences() {
    String currentText = cleanSpeechText(_incomingTextBuffer.toString());

    // If there is an unclosed tag wait for more chunks
    if (currentText.contains('<function') ||
        currentText.contains('<tool_call') ||
        currentText.contains('<memory>') ||
        currentText.contains('<think>')) {
      _adaptiveSegmentTimer?.cancel();
      _adaptiveSegmentTimer = null;
      _incomingTextBuffer.clear();
      _incomingTextBuffer.write(currentText);
      return;
    }

    if (!_firstSentenceSeen && !_aiGenerationComplete &&
        !currentText.contains('```') && !currentText.contains('<')) {
      final boundary = firstSpeechBoundary(currentText);
      if (boundary != null) {
        final prefix = currentText.substring(0, boundary);
        if (!RegExp(r'[.?!：。](?=\s|$)').hasMatch(prefix)) {
          _enqueueSentence(prefix.trim());
          currentText = currentText.substring(boundary);
        }
      }
    }
    currentText = splitSpeechSentences(currentText, _enqueueSentence);

    _incomingTextBuffer
      ..clear()
      ..write(currentText);
    _scheduleAdaptiveSegmentFlush();
  }

  /// When a model pauses inside a long clause, wait for a short real stream
  /// pause and split only at a word boundary. This starts TTS before the full
  /// response arrives without chopping Turkish/multilingual words or creating
  /// tiny fragments.
  void _scheduleAdaptiveSegmentFlush() {
    _adaptiveSegmentTimer?.cancel();
    _adaptiveSegmentTimer = null;
    final gen = _activeGeneration;
    if (gen == null || _aiGenerationComplete) return;

    final current = cleanSpeechText(_incomingTextBuffer.toString()).trim();
    if (current.length < speechSegmentMinimum) return;
    final speechGeneration = _speechGeneration;
    _adaptiveSegmentTimer = Timer(VoiceService._adaptiveSegmentPause, () {
      _adaptiveSegmentTimer = null;
      if (gen != _activeGeneration ||
          speechGeneration != _speechGeneration ||
          _aiGenerationComplete) {
        return;
      }

      final latest = cleanSpeechText(_incomingTextBuffer.toString()).trim();
      final splitIndex = adaptiveSplitIndex(latest);
      if (splitIndex == null) return;
      final chunk = latest.substring(0, splitIndex).trim();
      final remaining = latest.substring(splitIndex).trimLeft();
      if (chunk.length < speechSegmentMinimum) return;

      _incomingTextBuffer
        ..clear()
        ..write(remaining);
      VoiceTelemetry.mark(
        'adaptive speech chunk ready (${chunk.length} chars)',
      );
      _enqueueSentence(chunk);
      _checkForSentences();
    });
  }

  void _enqueueSentence(String sentence) {
    if (!Pref.read.enabled && !isFlowActive) return;
    final speechText = speakableText(sentence);

    if (speechText.trim().isEmpty) return;

    VoiceTelemetry.mark('sentence queued (${_sentenceQueue.length + 1})');
    VoiceTelemetry.mark(
      _firstSentenceSeen
          ? 'speakable sentence extracted'
          : 'first speakable sentence extracted',
    );
    VoiceTelemetry.mark('generation chunk ready (${speechText.length} chars)');
    _firstSentenceSeen = true;
    _sentenceQueue.add(speechText);
    if (_isSpeaking) {
      VoiceTelemetry.mark(
        'sentence prefetch eligible (queue=${_sentenceQueue.length})',
      );
      _startPrefetchIfNeeded();
    }
    _processQueue();
  }

  /// Keep at most one ordered look-ahead synthesis in flight. This is called
  /// both when the current sentence starts and when a later sentence arrives
  /// while playback is already running, which avoids queue starvation when
  /// punctuation arrives after sentence N has begun playing.
  void _startPrefetchIfNeeded() {
    _sentenceQueue.prefetch(_speechGeneration, (text) {
      VoiceTelemetry.mark(
        'TTS prefetch start for sentence ${_sentenceSequence + 1}',
      );
      return _remoteTts.synthesize(
        text,
        voiceId: _flowVoiceId(),
        telemetryLabel: 'sentence ${_sentenceSequence + 1}',
      );
    });
  }

  Future<void> _processQueue() async {
    final gen = _activeGeneration;
    if (gen == null) return; // No live session: nothing speaks.
    if (_isSpeaking) {
      // Already active.
      return;
    }

    // Safety Loop
    while (_sentenceQueue.isNotEmpty) {
      // Check if interrupted?
      // user logic might call stopSpeaking which clears queue.
      if (_sentenceQueue.isEmpty) break;

      _isSpeaking = true;
      _updateState(VoiceState.speaking);
      final int generation = _speechGeneration;
      final String next = _sentenceQueue.removeFirst();
      final sentenceNumber = ++_sentenceSequence;

      if (_lastPlaybackEndedAt != null) {
        VoiceTelemetry.mark(
          'sentence $sentenceNumber playback gap '
          '${DateTime.now().difference(_lastPlaybackEndedAt!).inMilliseconds}ms',
        );
      }

      // The sentence being spoken becomes the barge-in detector's echo
      // fingerprint: transcripts of these words arriving during playback are
      // speaker bounce, not the user. The transcript echo filter keeps the
      // same fingerprint so the words can never commit as user text either.
      _bargeIn.onAssistantSpeechStarted(next);
      _echoFilter.onAssistantSpeechStarted(next);

      debugPrint('[VoiceService] Speaking');

      final pending = _sentenceQueue.takeAudio(
        next,
        generation,
        () => _remoteTts.synthesize(
          next,
          voiceId: _flowVoiceId(),
          telemetryLabel: 'sentence $sentenceNumber',
        ),
      );
      // Start the next look-ahead before awaiting sentence N's bytes or
      // playback. It may complete entirely while N is being spoken.
      _startPrefetchIfNeeded();

      final Uint8List? audio = await pending;
      if (generation != _speechGeneration) return;
      if (gen != _activeGeneration) return;

      // speech_to_text deactivates the shared session when it stops. Release
      // the native fallback first so it cannot cut off assistant playback.
      if (IosVoiceAudioSession.isSupported &&
          _speechService.currentOwner != null &&
          !_speechService.isRemoteActive) {
        await _speechService.stopListening();
        if (generation != _speechGeneration || gen != _activeGeneration) return;
      }
      if (IosVoiceAudioSession.isSupported) {
        try {
          await IosVoiceAudioSession.activate();
        } catch (error) {
          // Playback can still succeed on the existing route. The failure is
          // observable, but must not turn a recoverable TTS fallback silent.
          debugPrint(
            '[VoiceService] Could not reactivate iOS voice audio',
          );
        }
        if (generation != _speechGeneration || gen != _activeGeneration) return;
      }

      // A null result means speech was unavailable — no balance, provider
      // down, no session. Voice mode falls back to the on-device voice rather
      // than going silent.
      bool spoken = false;
      if (audio != null) {
        spoken = await _remoteTts.play(
          audio,
          duplex: true,
          label: 'sentence $sentenceNumber',
        );
      }
      if (generation != _speechGeneration) return;
      if (gen != _activeGeneration) return;
      if (!spoken) {
        // The platform flutter_tts fallback does not expose decoded PCM
        // samples. Keep continuous idle motion instead of fabricating an
        // output waveform; remote PCM playback supplies the real envelope.
        _remoteTts.outputLevel.value = 0;
        try {
          final ready = await _nativeTtsReady.timeout(
            const Duration(seconds: 5),
          );
          if (generation != _speechGeneration || gen != _activeGeneration) {
            return;
          }
          if (ready) {
            await AndroidVoiceRoute.setActive(true);
            if (generation != _speechGeneration || gen != _activeGeneration) return;
            // The voice picker can change after the engine was initialized.
            await _flutterTts.setSpeechRate(.5 * Preferences.instance.rate);
            if (generation != _speechGeneration || gen != _activeGeneration) return;
            final result = await _flutterTts
                .speak(next)
                .timeout(Duration(seconds: 20 + next.length ~/ 8));
            if (result == 0) {
              debugPrint('[VoiceService] Native TTS declined playback.');
            }
          }
        } on TimeoutException {
          debugPrint('[VoiceService] Native TTS timed out');
          if (generation == _speechGeneration && gen == _activeGeneration) {
            await _stopNativeTts();
          }
        } catch (error) {
          debugPrint('[VoiceService] Native TTS playback failed');
        }
        if (generation != _speechGeneration || gen != _activeGeneration) return;
      }

      _isSpeaking = false;
      _lastPlaybackEndedAt = DateTime.now();
      _armInactivityTimer(gen);
    }

    // Loop Finished
    debugPrint("[VoiceService] Queue Finished.");
    VoiceTelemetry.mark('TTS queue finished — returning to listening');
    // The next transcript that arrives proves the post-TTS capture path is
    // alive end to end (mic frames → STT): it closes the "TTS completion →
    // next user audio forwarded" timing.
    _awaitingPostTtsTranscript = true;
    _isSpeaking = false;
    _sentenceQueue.discardAudio();
    // Natural end of playback: the post-TTS echo discard window starts, and
    // the autonomous-resume path below returns the session to listening
    // without the user doing anything.
    _bargeIn.onAssistantSpeechStopped();
    _echoFilter.onAssistantSpeechStopped();

    // Trigger Completion Logic (replaces the Handler callback logic)
    if (_aiGenerationComplete) {
      setAiGenerationComplete(true);
    }
  }
}
