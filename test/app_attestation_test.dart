import 'dart:async';

import 'package:cortex/network/app_attestation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final events = <(CheckStage, CheckIssue)>[];
  final calls = <bool>[];
  setUp(() {
    events.clear();
    calls.clear();
  });

  AppAttestation client(Future<String?> Function(bool) read,
      {Future<void> Function()? install}) => AppAttestation(
    install: install ?? () async {},
    wait: const Duration(milliseconds: 100),
    read: (force) {
      calls.add(force);
      return read(force);
    },
    report: (stage, issue) => events.add((stage, issue)),
  );

  test('a failed install can recover on the first real request', () async {
    var installs = 0;
    final sdk = client((_) async => 'valid', install: () async {
      if (++installs == 1) throw StateError('network unavailable');
    });
    expect(await sdk.activate(), isFalse);
    expect(await sdk.token(), 'valid');
    expect(events, [(CheckStage.activate, CheckIssue.network)]);
    expect(installs, 2);
  });

  test('warmup, chat and title share one read and one repair', () async {
    final sdk = client((force) async => force ? 'valid' : null);
    expect(await Future.wait([sdk.token(), sdk.token(), sdk.token()]),
        ['valid', 'valid', 'valid']);
    expect(calls, [false, true]);
    expect(events, [(CheckStage.read, CheckIssue.empty)]);
  });

  test('timeout recovers before dispatch', () async {
    final sdk = client((force) => force
        ? Future.value('valid') : Completer<String?>().future);
    expect(await sdk.token(), 'valid');
    expect(events, [(CheckStage.read, CheckIssue.timeout)]);
  });

  test('provider loss reinstalls it before refreshing', () async {
    var installs = 0;
    final sdk = client((force) async {
      if (!force) throw StateError('No AppCheckProvider installed.');
      return 'valid';
    }, install: () async { installs++; });
    expect(await sdk.token(), 'valid');
    expect(installs, 2);
    expect(events, [(CheckStage.read, CheckIssue.providerMissing)]);
  });

  test('explicit denial backs off and never sends raw diagnostics', () async {
    final sdk = client((_) async => throw StateError('403 private payload'));
    expect(await sdk.token(), isNull);
    expect(await sdk.token(force: true), isNull);
    expect(calls, [false]);
    expect(events, [(CheckStage.read, CheckIssue.denied)]);
    expect(events.toString(), isNot(contains('private payload')));
  });

  test('classifies SDK errors using only a fixed vocabulary', () {
    expect(classifyCheckError(StateError('Too many attempts')), CheckIssue.throttled);
    expect(classifyCheckError(StateError('App not registered')), CheckIssue.notRegistered);
    expect(classifyCheckError(StateError('PLAY_SERVICES_NOT_FOUND')), CheckIssue.playServices);
    expect(classifyCheckError(StateError('Play Integrity error')), CheckIssue.integrity);
    expect(classifyCheckError(StateError('opaque details')), CheckIssue.sdk);
  });

  test('retry is bounded when the network stays down', () async {
    final sdk = client((_) async => throw StateError('network error'));
    expect(await sdk.token(), isNull);
    expect(calls, [false, true]);
    expect(events.last, (CheckStage.refresh, CheckIssue.network));
  });
}
