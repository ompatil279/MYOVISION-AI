import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/passport.dart';
import 'package:myovision/vision/motion.dart';

import 'motion_profile_test.dart' show profiles;

void main() {
  test('matched spread and issue aggregation preserve measured values', () {
    final e = (lift: Lift.squat, time: DateTime(2027), reps: 3, seconds: 9);
    final s = SessionMark(
      e,
      profiles().single,
      ['Hip drift', 'Hip drift'],
      7,
      4,
    );
    expect(s.spread(true), 5);
    expect(s.spread(false), 0);
    expect(promptTotals([s]), {'Hip drift': 2});
    expect(progressCsv([s]), contains(',4,3,7,2'));
    expect(
      () => progressCsv([
        s,
        SessionMark(e, profiles({'view': 'Diagonal'}).single, [], null, null),
      ]),
      throwsStateError,
    );
  });
}
