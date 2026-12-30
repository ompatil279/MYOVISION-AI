import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/plan_progress.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  final date = DateTime(2026, 12, 31);
  final plan = {
    date: const [
      PlannedSet(Lift.curl, 8),
      PlannedSet(Lift.plank, 20),
      PlannedSet(Lift.curl, 6),
      PlannedSet(Lift.squat, 3),
    ],
  };
  test(
    'same-day matching uses chronological attempts once and separates holds',
    () {
      final result = compareSchedule(plan, [
        (
          lift: Lift.curl,
          reps: 7,
          seconds: 24,
          time: DateTime(2026, 12, 31, 19),
        ),
        (lift: Lift.curl, reps: 0, seconds: 12, time: date),
        (lift: Lift.plank, reps: 0, seconds: 21, time: date),
        (lift: Lift.squat, reps: 6, seconds: 12, time: DateTime(2027)),
        (
          lift: Lift.curl,
          reps: 12,
          seconds: 45,
          time: DateTime(2026, 12, 31, 20),
        ),
      ])[date]!;
      expect(result.results, [0, 21, 7, null]);
      expect(result.logged, 3);
      expect(result.met, 2);
      expect(result.unlogged.single.lift, Lift.squat);
      expect(result.line(1), contains('21 / 20 s'));
    },
  );
  test('no matching sets leaves the original draft intact', () {
    final result = compareSchedule(plan, [])[date]!;
    expect(result.met, 0);
    expect(result.unlogged, plan[date]);
    expect(result.line(1), contains('unlogged'));
  });
}
