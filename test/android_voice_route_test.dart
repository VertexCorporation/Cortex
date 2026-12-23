import 'package:cortex/chat/services/voice_audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.vertex.cortex/voice_audio');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('Android refreshes duplex route per turn and releases on exit', () async {
    final calls = <String>[];
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await AndroidVoiceRoute.setActive(true);
    await AndroidVoiceRoute.setActive(true);
    await AndroidVoiceRoute.setActive(false);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await AndroidVoiceRoute.setActive(true);
    expect(calls, ['activate', 'activate', 'deactivate']);
  });
}
