import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/data/gear.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test('weekly local dates cross years, reschedule without overwriting', () {
    final d = DateTime(2026, 12, 30);
    final next = DateTime(2027, 1, 6);
    final list = [const PlannedSet(Lift.curl, 5)];
    final plan = CalendarPlan.add({}, d, list, 2);
    list.clear();
    final copy = CalendarPlan.read(CalendarPlan.encode(plan));
    expect(copy[next]!.single.target, 5);
    expect(
      () => CalendarPlan.add(copy, next, copy[d]!, 1, move: d),
      throwsStateError,
    );
    expect(
      CalendarPlan.add(
        copy,
        DateTime(2027, 1, 8),
        copy[d]!,
        1,
        move: d,
      ).containsKey(d),
      isFalse,
    );
    expect(CalendarPlan.read('bad'), isEmpty);
  });
  test('bodyweight template uses no equipment', () {
    expect(Gear.body.lifts, containsAll(CalendarPlan.templates['Bodyweight']!));
  });
}
