import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/motion_profile.dart';

Map<String, dynamic> cycle(int low, {int step = 200}) => {
  'side': 0,
  'variation': 'Standard',
  'tracked': true,
  'quality': .9,
  'full': true,
  'ms': 4 * step,
  'trace': [
    [0, 160],
    [step, 130],
    [2 * step, low],
    [3 * step, 130],
    [4 * step, 160],
  ],
};
List<MotionProfile> profiles([Map changes = const {}]) => MotionProfile.parse(
  DateTime(2027),
  'squat',
  {
    'eventVersion': 1,
    'view': 'Side',
    'motionSetup': 'Body',
    'events': [cycle(85), cycle(90), cycle(40), cycle(80, step: 301)],
    ...changes,
  },
  body: 'Body',
  weighted: {'Pair', 'Added'},
);

void main() {
  test('interpolates by elapsed fraction and excludes gaps over 300 ms', () {
    final p = profiles().single;
    expect(p.reps.length, 3);
    expect(p.median.angles.length, 41);
    expect(p.median.angles[5], 145);
    expect(p.median.angles[20], 85);
    expect(p.median.span, 75);
    expect(p.low[20], 62.5);
    expect(p.high[20], 87.5);
    expect(
      CurveGap(p.median, MotionCurve.read(cycle(85, step: 300), 1)!).average,
      0,
    );
  });
  test('preserves original attempt IDs across rejected samples', () {
    final p = profiles({
      'events': [
        cycle(90),
        {...cycle(80), 'full': false},
        cycle(85),
        cycle(70),
      ],
    }).single;
    expect(p.reps.last.attempt, 4);
    expect(CurveGap(p.reps.first, p.reps.last).peak, 20);
  });
  test('rejects unsafe pairings and incomplete traces', () {
    for (final change in [
      {'side': 1},
      {'quality': .79},
      {'variation': 'Paused'},
      {'ms': 799},
      {'tracked': false},
      {
        'trace': [
          [0, 1],
          [0, 2],
          [800, 1],
        ],
      },
    ]) {
      expect(
        profiles({
          'events': [
            cycle(85),
            cycle(90),
            {...cycle(85), ...change},
          ],
        }).isEmpty,
        true,
      );
    }
    for (final bad in [
      {'view': null},
      {'motionSetup': 'Unknown'},
      {'motionSetup': 'Pair'},
      {'resistance': 3},
      {'resistance': double.nan},
      {'eventVersion': 0},
    ]) {
      expect(profiles(bad).isEmpty, true);
    }
  });
  test('equipment is part of identity even when load matches', () {
    final a = profiles({'motionSetup': 'Pair', 'resistance': 10}).single;
    final b = profiles({'motionSetup': 'Added', 'resistance': 10}).single;
    expect(a.key == b.key, false);
  });
  test('live measurements require exact context and sufficient tracking', () {
    final p = profiles().single;
    String? feedback(Map row, {String? view = 'Side', num? kg}) => p.feedback(
      row,
      lift: 'squat',
      variation: 'Standard',
      view: view,
      setup: 'Body',
      load: kg,
      body: 'Body',
    );
    expect(feedback(cycle(95)), 'Range 10° less vs reference');
    expect(feedback(cycle(85, step: 250)), 'Time +0.20 s vs reference');
    expect(feedback(cycle(85), view: null), null);
    expect(feedback(cycle(85), kg: 10), null);
    expect(feedback({...cycle(85), 'side': 1}), null);
    expect(feedback({...cycle(85), 'quality': .5}), null);
  });
}
