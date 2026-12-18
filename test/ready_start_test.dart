import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/vision/ready_start.dart';

import 'recognition_test.dart' show sample;

void main() {
  final clear = sample(Lift.curl, false);
  test('start needs continuous tracking and fires only once', () {
    final gate = ReadyStart()
      ..seconds = 3
      ..arm();
    for (int i = 0; i <= 3500; i += 100) {
      expect(gate.observe(clear, i, Lift.curl), i == 3000);
    }
    expect(gate.armed, isFalse);
  });
  test(
    'darkness, wrong exercise, a frame stall and cancellation reset the clock',
    () {
      final gate = ReadyStart()
        ..seconds = 3
        ..arm();
      for (int i = 0; i < 3000; i += 100) {
        gate.observe(clear, i, Lift.curl);
      }
      expect(gate.remaining, 1);
      gate.observe(Tracking(clear.joints, 1, 10), 3000, Lift.curl);
      expect(gate.remaining, isNull);
      gate.observe(clear, 3100, Lift.curl);
      gate.observe(clear, 3500, Lift.calf);
      expect(gate.remaining, isNull);
      gate.observe(clear, 3600, Lift.curl);
      expect(gate.observe(clear, 9000, Lift.curl), isFalse);
      expect(gate.remaining, 3);
      gate.cancel();
      expect(gate.observe(clear, 9100, Lift.curl), isFalse);
      expect(gate.remaining, isNull);
    },
  );
}
