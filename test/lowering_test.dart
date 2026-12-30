import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/tempo.dart';

Map cycle(int down) => {
  'full': true,
  'tracked': true,
  'quality': .9,
  'ms': 3000,
  'eccMs': down,
  'conMs': 3000 - down,
};
void main() {
  test('short lowering wins over on-pace full cycle only if enabled', () {
    expect(tempoCue(cycle(1200), 3, 2)?.speech, 'Lower more slowly.');
    expect(tempoCue(cycle(1200), 3, 0)?.speech, 'On pace.');
    expect(tempoCue(cycle(2500), 3, 2)?.speech, contains('Keep control'));
    for (final n in [1700, 2300]) {
      expect(loweringPace(cycle(n), 3, 2), Pace.matched);
    }
  });
  test('missing or impossible splits do not produce lowering cues', () {
    for (final n in [0, 3, 5]) {
      expect(loweringPace(cycle(2000), 3, n), isNull);
    }
    for (final extra in [
      {'conMs': null},
      {'eccMs': -1},
      {'eccMs': 2100},
      {'conMs': 0},
    ]) {
      expect(tempoCue({...cycle(1200), ...extra}, 3, 2)?.speech, 'On pace.');
    }
    for (final extra in [
      {'quality': .79},
      {'tracked': false},
      {'full': false},
    ]) {
      expect(tempoCue({...cycle(1200), ...extra}, 3, 2), isNull);
    }
  });
}
