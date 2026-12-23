import 'package:cortex/sync/preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('rollout requires renewed consent and retains prior progress', () async {
    SharedPreferences.setMockInitialValues({
      'cloud_sync_prefs_v1_alice': '{"enabled":true,"syncMedia":true,"wifiOnly":true,"knownWipeEpoch":7,"cursors":{"messages":{"t":51,"id":"m"}}}',
    });
    final prefs = await SyncPreferences.load('alice');
    expect(prefs.enabled, isFalse);
    expect(prefs.syncMedia, isFalse);
    expect(prefs.knownWipeEpoch, 7);
    expect(prefs.cursors['messages']?.docId, 'm');
    await prefs.save('alice');
    expect((await SyncPreferences.load('alice')).enabled, isFalse);
    prefs.enabled = true;
    await prefs.save('alice');
    expect((await SyncPreferences.load('alice')).enabled, isTrue);
    expect((await SyncPreferences.load('bob')).enabled, isFalse);
    prefs.enabled = false;
    await prefs.save('alice');
    expect((await SyncPreferences.load('alice')).enabled, isFalse);
  });
}
