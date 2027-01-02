import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/blocks.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test('only confirmed comparable work sets affect optional targets', () {
    final s = BlockStep(Lift.squat, 6, SetRole.work, 10, 90);
    final session = {
      'steps': [
        {...s.encode(), 'actualKg': 10, 'effort': 7, 'done': 6},
      ],
    };
    final rows = comparableHistory([session, session], s);
    expect(propose(s, rows)?.target, 7);
    expect(propose(s, [(n: 4, effort: 9, target: 6)])?.target, 5);
    s.kg = 9;
    expect(comparableHistory([session], s), isEmpty);
    s.role = SetRole.drop;
    expect(propose(s, rows), isNull);
  });
}
