import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/adaptive.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  Observation set(
    int day, {
    int? effort = 4,
    int partial = 0,
    double kg = 10,
  }) => (
    entry: (
      time: DateTime(2026, 10, day),
      lift: Lift.row,
      reps: 10,
      seconds: 31,
    ),
    report: {
      'loading': {'setup': Setup.pair.label},
      'coach': {'variation': 'Standard'},
      'resistance': kg,
      'partialReps': partial,
      'effort': effort,
    },
  );
  int target(List<Observation> rows, [CheckIn check = CheckIn.usual]) =>
      suggest(FocusArea.upper, Setup.pair, check, rows, 10).first.step.target;
  test('progression needs three days with matching loads and effort', () {
    expect(target([set(3), set(2), set(1)]), 11);
    expect(target([set(3), set(2), set(2)]), 10);
    expect(target([set(3), set(2), set(1, effort: null)]), 10);
    expect(target([set(3, kg: 20)]), 5);
    expect(target([set(3, partial: 1)]), 8);
    expect(target([set(3, effort: 9)]), 8);
    expect(target([set(3), set(2), set(1)], CheckIn.lighter), 7);
  });
  test('rest suppresses suggestions and bodyweight swaps weighted work', () {
    expect(
      suggest(FocusArea.upper, Setup.body, CheckIn.rest, [], null),
      isEmpty,
    );
    expect(
      suggest(
        FocusArea.upper,
        Setup.body,
        CheckIn.usual,
        [],
        null,
      ).map((v) => v.step.lift),
      [Lift.push, Lift.plank],
    );
  });
}
