import 'package:cortex/brand/icon.dart';
import 'package:cortex/crash_report.dart';
import 'package:cortex/security/notification_token.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cortex/chat/services/database.dart';
import 'package:cortex/security/devices.dart';
import 'package:cortex/security/lock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('security glyphs resolve to bundled Vertex SVG assets', () async {
    for (final icon in const [
      Icons.lock_outline, Icons.lock_open_rounded, Icons.key_rounded,
      Icons.shield_outlined, Icons.timer_outlined, Icons.verified_user_outlined,
      Icons.security_rounded, Icons.devices, Icons.smartphone_rounded,
      Icons.refresh, Icons.logout, Icons.logout_rounded, Icons.check_rounded,
      Icons.visibility_off_outlined, Icons.notifications_outlined, Icons.add_rounded,
    ]) {
      final asset = VertexIcon.assets[icon];
      expect(asset, isNotNull, reason: icon.toString());
      expect(await rootBundle.loadString(asset!), contains('<svg'));
    }
  });

  test('diagnostics never serialize exception content', () {
    expect(diagnosticType(StateError('private message')), 'StateError');
    expect(diagnosticType('private credential'), 'String');
  });

  test(
    'notification cache migrates once, rotates and clears on sign out',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({
        'fcm_token': 'old',
        'fcm_owner': 'a',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(await NotificationToken.read(prefs), 'old');
      expect(prefs.containsKey('fcm_token'), isFalse);
      await NotificationToken.save(prefs, 'changed', 'b');
      expect(prefs.getString('fcm_owner'), 'b');
      expect(prefs.containsKey('fcm_token'), isFalse);
      expect(await NotificationToken.clear(prefs), 'changed');
      expect(await NotificationToken.read(prefs), isNull);
      expect(prefs.containsKey('fcm_owner'), isFalse);
    },
  );

  test('account databases isolate signed-out and custom user IDs', () {
    expect(DbHelper.fileNameFor('existing_123'), 'chat_existing_123.sqlite');
    expect(DbHelper.fileNameFor(null), isNot('chat.sqlite'));
    expect(
      ['a/b', 'a:b', 'a_b', 'signed-out'].map(DbHelper.fileNameFor).toSet(),
      hasLength(4),
    );
    expect(
      DbHelper.fileNameFor('signed-out'),
      isNot(DbHelper.fileNameFor(null)),
    );
  });

  test('device lock is opt-in and malformed settings fail closed', () async {
    final lock = DeviceLock();
    FlutterSecureStorage.setMockInitialValues({});
    await lock.load();
    expect(lock.locked, isFalse);
    expect(lock.minutes, isNull);
    for (final n in [0, 1, 5, 15, 30, 60]) {
      FlutterSecureStorage.setMockInitialValues({DeviceLock.key: '$n'});
      await lock.load();
      expect(lock.locked, isTrue);
      expect(lock.minutes, n);
    }
    FlutterSecureStorage.setMockInitialValues({DeviceLock.key: 'invalid'});
    await lock.load();
    expect(lock.minutes, 0);
    expect(lock.locked, isTrue);
  });

  test('local failed sign-ins are bounded and isolated per account', () async {
    FlutterSecureStorage.setMockInitialValues({});
    for (var i = 0; i < 12; i++) {
      await Devices.recordFailure('A@example.org');
    }
    expect(await Devices.failures('a@example.org'), hasLength(10));
    expect(await Devices.failures('b@example.org'), isEmpty);
    expect(await Devices.failures(null), isEmpty);
  });

  testWidgets(
    'idle lock hides previous content and interaction resets the timer',
    (tester) async {
      final lock = DeviceLock.instance;
      lock.ready = true;
      lock.minutes = 1;
      lock.locked = false;
      await tester.pumpWidget(
        const MaterialApp(
          home: SecurityGate(
            child: Scaffold(body: Center(child: Text('Private chat'))),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 50));
      await tester.tap(find.text('Private chat'));
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Private chat'), findsOneWidget);
      // A hidden Flutter view stops producing frames. Assert the remaining
      // idle deadline after the real binding resumes.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Private chat'), findsOneWidget);
      await tester.pump(const Duration(seconds: 41));
      expect(find.text('Private chat'), findsNothing);
      expect(find.byWidgetPredicate((w) => w is VertexIcon && w.icon == Icons.lock_outline), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
