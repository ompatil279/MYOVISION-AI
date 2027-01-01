import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/rhythm.dart';

import 'tempo_test.dart' show row;

void main() {
  test('partial and weak events split streaks without shifting indices', () {
    final r = Rhythm(
      [
        row(3000),
        {...row(3000), 'full': false},
        row(3000),
        row(3000),
        {...row(3000), 'quality': .2},
        row(3000),
      ],
      3,
      0,
    );
    expect([r.best, r.start, r.count], [2, 2, 4]);
    expect(r.shift, isNull);
  });
  test('median of non-overlapping trios resists one long pause', () {
    final r = Rhythm(
      [2000, 2200, 9000, 3000, 3200, 3400].map(row).toList(),
      0,
      0,
    );
    expect(r.median, 3100);
    expect(r.shift, 1000);
    expect(r.best, 0);
    expect(Rhythm([row(3000)], 3, 0).median, isNull);
  });
  test('lowering needs a complete split before counting a target hit', () {
    expect(classifyBeat(row(3000), 3, 2), Beat.unknown);
    expect(
      classifyBeat({...row(3000), 'eccMs': 1000, 'conMs': 2000}, 3, 2),
      Beat.quick,
    );
    expect(
      classifyBeat({...row(3000), 'eccMs': 2000, 'conMs': 1000}, 3, 2),
      Beat.steady,
    );
    expect(classifyBeat(row(5000), 3, 0), Beat.slow);
    expect(classifyBeat(row(5000), 0, 0), Beat.measured);
  });
}
