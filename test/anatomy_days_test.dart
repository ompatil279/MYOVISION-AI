import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/shell.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'counts distinct local days over four weeks without zero or future sets',
    () {
      final now = DateTime(2027, 1, 30);
      final result = muscleDays([
        for (final i in [0, 0, 27, 28, -1])
          (
            time: now.subtract(Duration(days: i)),
            lift: Lift.squat,
            seconds: 15,
            reps: 3,
          ),
      ], now);
      expect(result['Quadriceps'], 2);
    },
  );
}
