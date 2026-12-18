import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/recap.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  Entry set(int d, {int reps = 4, Lift lift = Lift.curl, int seconds = 20}) =>
      (time: DateTime(2027, 1, d), reps: reps, lift: lift, seconds: seconds);
  test('Friday comparison excludes previous weekend and future entries across years', () {
    final w = WeekRecap([
      set(-3),
      set(-2),
      set(1),
      set(2),
      set(-6),
      set(-5),
      set(-4),
    ], DateTime(2027, 1, 1));
    expect(w.current.length, 3);
    expect(w.previous, [set(-6)]);
    expect(w.date(0), DateTime.utc(2026, 12, 28));
    expect(w.active, 3);
  });
  test('duplicate dates count one day and earlier weeks include Sunday', () {
    final w = WeekRecap(
      [set(3), set(3), set(-4)],
      DateTime(2027, 1, 4),
      offset: 1,
    );
    expect(w.current.length, 2);
    expect(w.active, 1);
    expect(w.previous.length, 1);
  });
  test('records separate holds from reps, skip zero and keep earliest tie', () {
    final b = bestSets([
      set(2),
      set(1),
      set(3, lift: Lift.plank, seconds: 40),
      set(4, lift: Lift.plank),
      set(1, lift: Lift.row, reps: 0),
    ]);
    expect(b.length, 2);
    expect(b[Lift.curl], set(1));
    expect(b[Lift.plank]!.seconds, 40);
  });
}
