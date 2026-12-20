import 'package:cortex/settings/preferences.dart';
import 'package:cortex/chat/messages/messages.dart';
import 'package:cortex/chat/services/firewall.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = Preferences.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs.load(await SharedPreferences.getInstance());
  });

  test('neutral profile changes no prompt and keeps existing behavior', () {
    expect(Pref.values.length, 26);
    expect(prefs.instruction, '');
    expect(Pref.keyboard.enabled && Pref.read.enabled && Pref.follow.enabled, true);
    expect(Pref.privacy.enabled || Pref.wifi.enabled, false);
    expect(Preferences.copyText('**Hi**'), '**Hi**');
  });

  test('independent writes survive reload and all choices are bounded', () async {
    await Future.wait([for (final p in Pref.values) prefs.apply({p:p.count - 1})]);
    prefs.load(await SharedPreferences.getInstance());
    for (final p in Pref.values) {
      expect(p.value, p.count - 1, reason: p.name);
    }
    expect(Pref.replyLanguage.count, languageNames.length);
    expect(Pref.dictation.count, languageCodes.length);
    expect(prefs.instruction, contains(languageNames.last));
    expect(PromptFirewall.sanitizeCustomInstruction(prefs.instruction), prefs.instruction);
    expect(prefs.font, greaterThan(1));
    expect(prefs.rate, 1.2);
    await expectLater(prefs.apply({Pref.font: 99}), throwsRangeError);
    await prefs.apply({Pref.font: 0});
    expect(prefs.font, lessThan(1));
  });

  test('ignores corrupt keys and unknown preferences', () async {
    final store = await SharedPreferences.getInstance();
    await store.setString(Preferences.key, '{"tone":-3,"unknown":1,"dictation":1000,"space":2}');
    prefs.load(store);
    expect(Pref.space.value, 2);
    expect(prefs.instruction, '');
    expect(Pref.dictation.value, 0);
  });

  test('plain copy leaves fenced code unchanged', () async {
    await prefs.apply({Pref.plain:1});
    expect(Preferences.copyText('## **One**\n[Two](url)\n```dart\nx_y_z * 2\n```'),
        'One\nTwo\nx_y_z * 2');
  });

  test('timestamps survive tokens, edits and SQLite round trip', () {
    final msg = Message(text:'hi', isUserMessage:false, sentAt:123456);
    final edited = msg.copyWith(text:'hey').copyWithText('hello');
    expect(Message.fromMap(edited.toMap()).sentAt, 123456);
    expect(Message.fromMap(edited.toMap()..remove('ts')).sentAt, isNull);
  });
}
