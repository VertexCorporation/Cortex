part of '../tts.dart';

extension _TtsServiceRemote on TtsService {
  Future<void> _speakInternal(String textChunk) async {
    final generation = _generation;
    _currentText = textChunk; // This is the chunk currently being spoken
    _state = TtsState.playing;
    _publishChanges();

    // The picked voice first. It falls back rather than failing, so a device
    // that cannot reach it still reads the message aloud.
    if (await _speakRemote(textChunk) || generation != _generation) return;

    _engine = _TtsEngine.device;
    await _flutterTts.setSpeechRate(.5 * Preferences.instance.rate);
    if (generation == _generation && _state == TtsState.playing) {
      await _flutterTts.speak(textChunk);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REMOTE VOICE
  // ─────────────────────────────────────────────────────────────────────────

  /// Splits text into pieces the server will accept, breaking at sentence
  /// ends where it can and mid-text only when a single sentence is too long
  /// to send.
  List<String> _splitForRemote(String text) {
    final pieces = <String>[];
    final sentences = text.split(RegExp(r'(?<=[.!?…])\s+'));

    var current = "";
    void flush() {
      final trimmed = current.trim();
      if (trimmed.isNotEmpty) pieces.add(trimmed);
      current = "";
    }

    for (var sentence in sentences) {
      // Start playback on a short phrase. Keep the remaining chunks large.
      if (pieces.isEmpty && current.isNotEmpty &&
          current.length + sentence.length > 90) {
        flush();
      }
      if (pieces.isEmpty && current.isEmpty && sentence.length > 90) {
        final boundary = sentence.lastIndexOf(' ', 90);
        if (boundary >= 32) {
          pieces.add(sentence.substring(0, boundary).trim());
          sentence = sentence.substring(boundary + 1);
        }
      }
      if (sentence.length > TtsService._remoteChunkLimit) {
        flush();
        for (var i = 0; i < sentence.length;) {
          var end = (i + TtsService._remoteChunkLimit).clamp(0, sentence.length);
          if (end < sentence.length) {
            final boundary = sentence.lastIndexOf(' ', end);
            if (boundary > i + TtsService._remoteChunkLimit ~/ 2) end = boundary;
            if ((sentence.codeUnitAt(end) & 0xfc00) == 0xdc00) end--;
          }
          pieces.add(sentence.substring(i, end).trim());
          i = end;
        }
        continue;
      }
      if (current.length + sentence.length + 1 > TtsService._remoteChunkLimit) flush();
      current = current.isEmpty ? sentence : "$current $sentence";
      if (pieces.isEmpty && current.length >= 48) flush();
    }
    flush();

    return pieces.where((p) => p.isNotEmpty).toList(growable: false);
  }

  /// Starts the remote voice. Returns false when it could not speak at all,
  /// leaving nothing playing so the caller can use the device engine.
  Future<bool> _speakRemote(String text) async {
    final generation = _generation;
    await _stopRemote();
    if (generation != _generation) return true;
    final pieces = _splitForRemote(text);
    if (pieces.isEmpty) return false;

    // Offsets are measured against the text actually spoken, so the progress
    // bar tracks the whole message rather than restarting at each piece.
    final starts = <int>[];
    var offset = _currentOffset;
    for (final piece in pieces) {
      offset = _originalText.indexOf(piece, offset);
      if (offset < 0) return false;
      starts.add(offset);
      offset += piece.length;
    }

    _chunks = pieces;
    _chunkStarts = starts;
    _engine = _TtsEngine.remote;

    if (await _playChunk(0) || generation != _generation) return true;

    // Nothing was produced; leave no trace for the device engine to trip over.
    _engine = _TtsEngine.device;
    _chunks = const [];
    _chunkStarts = const [];
    return false;
  }

  Future<bool> _playChunk(int index) async {
    if (index < 0 || index >= _chunks.length) return false;

    final generation = _generation;
    final prepared = _nextAudioIndex == index ? _nextAudio : null;
    _nextAudio = null;
    _nextAudioIndex = -1;
    _playingPiece = -1;
    final bytes = await (prepared ??
        RemoteTtsService.instance.synthesize(_chunks[index]));
    if (generation != _generation) return true;
    if (bytes == null) return false;

    try {
      final player = _remotePlayer ??= AudioPlayer();
      await player.stop();
      if (generation != _generation) return true;

      await _remoteComplete?.cancel();
      await _remotePosition?.cancel();
      await _remoteDurationSub?.cancel();

      if (generation != _generation) return true;
      // Duration arrives after playback starts, so progress within a piece is
      // reported only once it is known. Until then the bar sits at the piece's
      // starting offset rather than jumping around.
      _remoteDurationCache = null;
      _remoteDurationSub = player.onDurationChanged.listen((d) {
        if (generation == _generation) _remoteDurationCache = d;
      });

      _remotePosition = player.onPositionChanged.listen((position) {
        if (generation == _generation && _playingPiece == index) {
          _reportRemoteProgress(index, position);
        }
      });

      _remoteComplete = player.onPlayerComplete.listen((_) {
        if (generation == _generation && _playingPiece == index) {
          unawaited(_advanceRemote(index));
        }
      });

      if (generation != _generation) return true;
      _playingPiece = index;
      await player.play(
        BytesSource(bytes, mimeType: RemoteTtsService.mimeTypeForBytes(bytes)),
      );
      if (generation != _generation) return true;
      try {
        await player.setPlaybackRate(Preferences.instance.rate);
      } catch (_) {
        // Some audio backends only support the original playback speed.
      }
      if (generation != _generation) return true;
      if (_state == TtsState.paused) {
        await player.pause();
        return true;
      }
      _state = TtsState.playing;
      _publishChanges();
      return true;
    } catch (e) {
      debugPrint("[TtsService] Remote playback failed");
      return false;
    }
  }

  void _reportRemoteProgress(int index, Duration position) {
    if (_engine != _TtsEngine.remote || _originalText.isEmpty) return;
    if (index >= _chunkStarts.length) return;

    final total = _remoteDurationCache;
    final chunkLength = _chunks[index].length;

    var within = 0.0;
    if (total != null && total.inMilliseconds > 0) {
      // Buffer one piece near the end, not the whole paid message.
      if (_state == TtsState.playing && !_isInterrupted &&
          _nextAudio == null && index + 1 < _chunks.length &&
          (total - position).inMilliseconds <= 3200 * Preferences.instance.rate) {
        _nextAudioIndex = index + 1;
        _nextAudio = RemoteTtsService.instance.synthesize(_chunks[index + 1]);
      }
      within = position.inMilliseconds / total.inMilliseconds;
      if (within > 1.0) within = 1.0;
    }

    final spoken = _chunkStarts[index] + (chunkLength * within);
    _progress = (spoken / _originalText.length).clamp(0.0, 1.0);
    _publishChanges();
  }

  /// Moves to the next piece, or settles as finished.
  Future<void> _advanceRemote(int finished) async {
    if (_engine != _TtsEngine.remote) return;
    if (_isInterrupted || _state == TtsState.paused) return;

    final next = finished + 1;
    if (next < _chunks.length) {
      final generation = _generation;
      if (await _playChunk(next) || generation != _generation) return;
      _currentOffset = _chunkStarts[next];
      _engine = _TtsEngine.device;
      await _flutterTts.setSpeechRate(.5 * Preferences.instance.rate);
      if (generation == _generation &&
          _state == TtsState.playing && _currentOffset < _originalText.length) {
        await _flutterTts.speak(_originalText.substring(_currentOffset));
      }
      return;
    }

    _state = TtsState.idle;
    _progress = 1.0;
    _publishChanges();

    _ttsTimer = Timer(const Duration(milliseconds: 2000), () {
      if (_state == TtsState.idle) {
        _progress = 0.0;
        _currentText = '';
        _publishChanges();
      }
    });
  }

  Future<void> _stopRemote() async {
    _nextAudio = null;
    _nextAudioIndex = -1;
    _playingPiece = -1;
    await _remoteComplete?.cancel();
    await _remotePosition?.cancel();
    await _remoteDurationSub?.cancel();
    _remoteComplete = null;
    _remotePosition = null;
    _remoteDurationSub = null;
    _remoteDurationCache = null;
    try {
      await _remotePlayer?.stop();
    } catch (_) {}
  }
}
