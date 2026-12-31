import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/device_trial.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map sample(int i) => {
    'os': 'Android',
    'level': 90 - i,
    'thermal': i,
    'unplugged': true,
  };
  test('peak follows OS categories and phone drop uses endpoints', () {
    final d = DeviceTrial();
    for (int i = 0; i < 5; i++) {
      d.record(i * 15000, sample(i));
    }
    expect(d.summary, contains('4 percentage points'));
    expect(d.summary, contains('Android · critical'));
    final ios = DeviceTrial()..record(0, {...sample(2), 'os': 'iOS'});
    expect(ios.summary, contains('iOS · serious'));
    expect(ios.summary, contains('Battery drop · unavailable'));
  });
  test('unknown, charging, gaps and rising charge suppress comparisons', () {
    for (final row in [
      null,
      {...sample(2), 'unplugged': false},
      {...sample(2), 'level': 99},
      {...sample(2), 'level': null},
      'skip',
    ]) {
      final d = DeviceTrial();
      for (int i = 0; i < 5; i++) {
        if (i == 2 && row == 'skip') continue;
        d.record(i * 15000, i == 2 ? row as Map? : sample(i));
      }
      expect(d.summary, contains('Battery drop · unavailable'));
    }
  });
  test('channel throttles, terminates and handles missing host', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(DeviceTrial.channel, (
      MethodCall call,
    ) async {
      expect(call.method, 'sample');
      return sample(calls++);
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceTrial.channel, null),
    );
    final d = DeviceTrial();
    await d.poll(0);
    await d.poll(1000);
    await d.poll(15000);
    d.closed = true;
    await d.poll(45000);
    expect(calls, 2);
    messenger.setMockMethodCallHandler(DeviceTrial.channel, null);
    final missing = DeviceTrial();
    await missing.poll(0);
    expect(missing.summary, contains('thermal state · unavailable'));
  });

  test(
    'brief interruptions suppress drop but preserve the thermal evidence',
    () {
      final d = DeviceTrial();
      for (int i = 0; i < 5; i++) {
        d.record(i * 15000, sample(i));
        if (i == 2) d.interrupt();
      }
      expect(d.drop, isNull);
      expect(d.summary, contains('paused'));
      expect(d.peakLabel, 'critical');
    },
  );
  test(
    'review waits for a pending periodic sample before the endpoint',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final gate = Completer<void>();
      var calls = 0;
      messenger.setMockMethodCallHandler(DeviceTrial.channel, (call) async {
        if (++calls == 1) await gate.future;
        return sample(calls);
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(DeviceTrial.channel, null),
      );
      final d = DeviceTrial();
      final first = d.poll(0);
      final last = d.poll(120, finalReading: true);
      gate.complete();
      await Future.wait([first, last]);
      expect(d.samples, 2);
      expect(d.ended, 120);
      expect(d.last, 88);
    },
  );
}
