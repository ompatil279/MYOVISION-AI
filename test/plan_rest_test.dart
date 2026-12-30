import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';

void main() {
  test('old plans retain exact encoding for checkpoint comparison', () {
    const raw = '[["squat",7],["curl",5]]';
    expect(PlannedSet.encode(PlannedSet.decode(raw)), raw);
    expect(
      PlannedSet.decode('[["squat",7,-1],["curl",3,60,90],["curl",3,90.0]]'),
      isEmpty,
    );
    expect(
      () =>
          PlannedSet.encode([const PlannedSet(Lift.squat, 7, restAfter: 999)]),
      throwsArgumentError,
    );
  });
  test('presets survive calendar and checkpoint round trips', () {
    const plan = [
      PlannedSet(Lift.squat, 8, restAfter: 90),
      PlannedSet(Lift.plank, 15),
    ];
    final day = DateTime(2027);
    final items = CalendarPlan.read(CalendarPlan.encode({day: plan}))[day]!;
    final saved = Checkpoint.read(Checkpoint('r', items, [8], 90000).encode())!;
    expect(saved.plan.first.restAfter, 90);
    expect(saved.next.restAfter, isNull);
    expect(saved.remaining(25000), 65);
  });
  test('set override affects one timer only and honors adjustments', () {
    final timer = RestTimer()..seconds = 120;
    timer.start(0, overrideSeconds: 45);
    expect(timer.remaining(1000), 44);
    timer.adjust(1000, 30);
    expect(timer.remaining(1000), 74);
    timer.start(80000);
    expect(timer.remaining(80000), 120);
  });
}
