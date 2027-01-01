import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/phase_lens.dart';

Map sample(int d, [int u = 1000]) => {
  'full': true,
  'tracked': true,
  'quality': .9,
  'side': 0,
  'variation': 'Standard',
  'ms': d + u,
  'eccMs': d,
  'conMs': u,
};

void main() {
  test('detects a sustained split change even at constant total duration', () {
    final rows = [
      sample(1000),
      sample(1000),
      sample(1000),
      sample(800, 1200),
      sample(700, 1300),
    ];
    expect(phaseShift(rows, 3), isNull);
    expect(phaseShift(rows, 4)?.label, 'Lowering 0.25 s shorter');
    rows[3] = sample(801);
    expect(phaseShift(rows, 4), isNull);
    rows[3] = sample(1300);
    expect(phaseShift(rows, 4), isNull);
  });

  test('uses median and requires both absolute and relative thresholds', () {
    final rows = [
      sample(2000),
      sample(8000),
      sample(2000),
      sample(2300, 1400),
      sample(2300, 1600),
    ];
    expect(phaseShift(rows, 4)?.label, 'Lifting 0.50 s longer');
    rows[4] = sample(2300);
    expect(phaseShift(rows, 4), isNull);
  });

  test('no bridging partial attempts, side changes or corrupt samples', () {
    for (final override in [
      {'tracked': false},
      {'quality': .79},
      {'full': false},
      {'side': 1},
      {'variation': 'Wide'},
      {'eccMs': 0},
      {'ms': 1999},
      {'conMs': null},
    ]) {
      final rows = [
        sample(1000),
        {...sample(1000), ...override},
        sample(1000),
        sample(1500),
        sample(1600),
      ];
      expect(phaseShift(rows, 4), isNull);
    }
  });

  test('only live rows may omit the set variation', () {
    final rows = [
      1000,
      1000,
      1000,
      1500,
      1600,
    ].map((d) => sample(d)..remove('variation')).toList();
    expect(phaseShift(rows, 4), isNull);
    expect(phaseShift(rows, 4, live: true)?.delta, 550);
  });
}
