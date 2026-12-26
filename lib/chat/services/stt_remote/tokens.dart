part of '../stt_remote.dart';

extension _RemoteSttServiceTokens on RemoteSttService {
  Future<Map<String, dynamic>> _deviceContext() async {
    final cached = _context;
    if (cached != null) return cached;

    final gathered = <String, dynamic>{};
    try {
      gathered["build"] = (await PackageInfo.fromPlatform()).buildNumber;
    } catch (_) {}
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await plugin.androidInfo;
        gathered["device"] = "${a.manufacturer} ${a.model}";
        gathered["os"] =
            "Android ${a.version.release} (SDK ${a.version.sdkInt})";
      } else if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        gathered["device"] = i.utsname.machine;
        gathered["os"] = "iOS ${i.systemVersion}";
      }
    } catch (_) {}

    _context = gathered;
    return gathered;
  }

  // Failure codes can be sent to the server. Never include response or socket details.
  void _fail(String code, [Object? detail]) {
    _lastFailure = code;
    debugPrint("[RemoteStt] $_lastFailure");
  }

  /// Sends the last failure on its own, buying nothing.
  ///
  /// Used when the session ends before a token is needed. The server
  /// recognises `reportOnly` and logs without charging, so diagnosing a broken
  /// microphone never costs the user credits.
  Future<void> _report() async {
    final failure = _lastFailure;
    if (failure == null) return;
    _lastFailure = null;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final idToken = await user.getIdToken();
      if (idToken == null) return;

      await _dio.post<dynamic>(
        RemoteSttService._tokenEndpoint,
        data: <String, dynamic>{
          'lastFailure': failure,
          'reportOnly': true,
          if (_stickyRoute?.provider != null)
            'provider': _stickyRoute!.provider,
          if (_stickyRoute?.model != null) 'model': _stickyRoute!.model,
          ...await _deviceContext(),
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } catch (e) {
      debugPrint("[RemoteStt] Could not report failure");
    }
  }

  void _tokensSetLanguageState(VoiceLanguageState state) {
    _languageState = state;
  }

  Future<SttRoute?> _fetchDynamicRoute({String? mode, String? token}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final idToken = token ?? await user.getIdToken();
      if (idToken == null) return null;
      final route = _stickyRoute;
      final response = await requestSpeechToken(
        _dio,
        RemoteSttService._routeEndpoint,
        idToken: idToken,
        data: <String, dynamic>{
          'mode': ?mode,
          ..._languageState.toJson(),
          if (_failedRouteProviders.isNotEmpty)
            'excludeProviders': _failedRouteProviders.toList(growable: false),
          if (route != null) 'currentRoute': route.toRequestJson(),
        },
      );
      final data = decodeSttRouteBody(response.data);
      if (response.statusCode != 200) {
        dailyVoiceLimitReached = RemoteSttService.isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        fallbackBlocked = RemoteSttService.blocksSpeechFallback(response.statusCode);
        _fail(
          RemoteSttService.mintRefusalCode('stt_route', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} ${RemoteSttService.refusalBodyPreview(response.data)}',
        );
        return null;
      }
      final parsed = SttRoute.fromBody(data);
      if (parsed == null) {
        _fail('STT_ROUTE_MALFORMED', '200 without provider/model/token');
        return null;
      }
      _stickyRoute = parsed;
      VoiceTelemetry.mark(
        'STT route selected provider=${parsed.provider} model=${parsed.model} '
        'sticky=${data?['explain'] is Map && (data?['explain'] as Map)['reason'] == 'sticky_session_route'}',
      );
      return parsed;
    } catch (error) {
      _fail('STT_ROUTE_REQUEST_FAILED', error);
      return null;
    }
  }

  /// Asks the server for a short-lived Deepgram token. Returns null when
  /// dictation is unavailable — no session, no balance, provider down.
  Future<_SpeechLease?> _fetchToken({String? mode}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      VoiceTelemetry.mark('STT lease auth start');
      final idToken = await user.getIdToken();
      if (idToken == null) return null;

      final previousFailure = _lastFailure;
      _lastFailure = null;

      VoiceTelemetry.mark('STT lease request start');
      final response = await requestSpeechToken(
        _dio,
        RemoteSttService._tokenEndpoint,
        idToken: idToken,
        data: <String, dynamic>{
          if (previousFailure != null) ...{
            'lastFailure': previousFailure,
            ...await _deviceContext(),
          },
          'mode': ?mode,
        },
      );

      fallbackBlocked = RemoteSttService.blocksSpeechFallback(response.statusCode);
      final data = decodeSpeechTokenResponse(response.data);
      if (response.statusCode != 200) {
        // Only the exact 403 + voice_daily_limit pair raises the limit flag
        // (see isDailyVoiceLimitRefusal): a plain outage must never look
        // like a spent allowance, because the takeover and the UI both
        // branch on it.
        dailyVoiceLimitReached = RemoteSttService.isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        // A non-JSON 5xx (a platform cold-start crash page) degrades to a
        // named failure code instead of a crash or a silent null; the code
        // and the body preview ride to the server with the next token
        // request, which is how an OOM at the endpoint becomes visible
        // without a device log.
        _fail(
          RemoteSttService.mintRefusalCode('deepgram', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} '
          '${RemoteSttService.refusalBodyPreview(response.data)}',
        );
        VoiceTelemetry.mark('STT lease refused (HTTP ${response.statusCode})');
        debugPrint("[RemoteStt] Token declined: HTTP ${response.statusCode}");
        return null;
      }
      final token = data?['token'];
      if (token is! String || token.isEmpty) {
        // HTTP 200 without a usable token is a server-side defect; without
        // saying so it is indistinguishable from a mint that never happened.
        _fail("DEEPGRAM_MINT_MALFORMED", "200 without a usable token");
        return null;
      }
      final sessionId = data?['sessionId'];
      final model = data?['model'];
      final voice = _readVoiceFields(data);
      final provider = data?['provider'] == 'assemblyai'
          ? 'assemblyai'
          : 'deepgram';
      VoiceTelemetry.mark('STT lease granted ($provider)');
      return _SpeechLease(
        token: token,
        sessionId: sessionId is String ? sessionId : null,
        provider: provider,
        model: model is String ? model : null,
        allowanceVoiceSeconds: voice?['allowanceSeconds'],
        remainingVoiceSeconds: voice?['remainingSeconds'],
        reservedVoiceSeconds: voice?['reservedSeconds'],
      );
    } catch (e) {
      _fail("DEEPGRAM_MINT_REQUEST_FAILED", e);
      debugPrint("[RemoteStt] Token request failed");
      return null;
    }
  }

  Future<_SpeechLease?> _fetchAssemblyToken({String? mode}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final idToken = await user.getIdToken();
      if (idToken == null) return null;

      final response = await requestSpeechToken(
        _dio,
        RemoteSttService._assemblyTokenEndpoint,
        idToken: idToken,
        data: mode == null
            ? const <String, dynamic>{}
            : <String, dynamic>{'mode': mode},
      );
      fallbackBlocked = RemoteSttService.blocksSpeechFallback(response.statusCode);
      final data = decodeSpeechTokenResponse(response.data);
      if (response.statusCode != 200) {
        // Same exact-pair rule as the Deepgram mint: only 403 +
        // voice_daily_limit means the pool is spent; a 401 or a non-JSON
        // 5xx crash page is an outage, never a spent allowance.
        dailyVoiceLimitReached = RemoteSttService.isDailyVoiceLimitRefusal(
          response.statusCode,
          data,
        );
        _fail(
          RemoteSttService.mintRefusalCode('assemblyai', response.statusCode),
          'contentType=${response.headers.value(Headers.contentTypeHeader)} '
          '${RemoteSttService.refusalBodyPreview(response.data)}',
        );
        VoiceTelemetry.mark(
          'STT assembly lease refused (HTTP ${response.statusCode})',
        );
        return null;
      }
      final token = data?['token'];
      if (token is! String || token.isEmpty) {
        _fail("ASSEMBLY_MINT_MALFORMED", "200 without a usable token");
        return null;
      }
      final sessionId = data?['sessionId'];
      final model = data?['model'];
      final voice = _readVoiceFields(data);
      VoiceTelemetry.mark('STT assembly lease granted');
      return _SpeechLease(
        token: token,
        sessionId: sessionId is String ? sessionId : null,
        provider: 'assemblyai',
        model: model is String ? model : null,
        allowanceVoiceSeconds: voice?['allowanceSeconds'],
        remainingVoiceSeconds: voice?['remainingSeconds'],
        reservedVoiceSeconds: voice?['reservedSeconds'],
      );
    } catch (e) {
      _fail("ASSEMBLY_MINT_REQUEST_FAILED", e);
      debugPrint("[RemoteStt] AssemblyAI token request failed");
      return null;
    }
  }
}
