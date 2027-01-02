import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/kinematics.dart';
import 'package:myovision/vision/motion.dart';

import 'coach_test.dart' show motion;

void main() {
  test('inclusive windows preserve gaps, exact edges and reversed bounds', () {
    final s = Signal(null);
    for (final t in [0, 100, 211, 1000, 9000]) {
      s.frames.add(ObservationFrame(t, '', const [], const []));
    }
    const edges = [-10, 0, 1, 98, 100, 211, 313, 1000, 8999, 9000, 9001];
    for (final a in edges) {
      for (final b in edges) {
        expect(s.window(a, b), s.frames.where((p) => p.ms >= a && p.ms <= b));
      }
    }
  });
  test('consent, visibility, temporal gaps and all six bilateral axes', () {
    final log = PoseLog();
    void add(int ms, {bool consent = true, double q = .9}) => log.add(
      motion(80, quality: q),
      ms,
      Lift.curl,
      'Up',
      consent,
      null,
      true,
    );
    add(0, consent: false);
    expect(log.report(Lift.curl), isNull);
    add(100);
    add(120);
    add(200, q: .6);
    add(700);
    final s = Signal({'signals': log.report(Lift.curl)});
    expect(s.frames.length, 3);
    expect(s.near(430), isNull);
    expect(s.frames.first.angles.whereType<int>().length, 12);
    expect(s.frames.first.angle(AxisJoint.elbow, 0), closeTo(80, 1));
    expect(s.frames[1].point(13), isNull);
    expect(log.report(Lift.push), isNull);
  });
  test('capture cap, cue without pose storage and peak timing', () {
    final log = PoseLog();
    log.add(motion(90), 0, Lift.curl, 'Up', false, (
      title: 'Elbow drift',
      tip: 'Steady',
      evidence: 'Observed',
      joints: {13},
    ), true);
    expect(log.cues.single['ids'], [13]);
    expect(log.frames, isEmpty);
    for (int i = 0; i < 905; i++) {
      log.add(
        motion(i == 2 ? 60 : 140),
        100 * i,
        Lift.curl,
        'Up',
        true,
        null,
        true,
      );
    }
    expect(log.frames.length, 900);
    expect(log.limited, isTrue);
    expect(peakTime(log.frames.take(4).toList(), AxisJoint.elbow, 0), 200);
    expect(
      peakTime(
        [log.frames[0], ...log.frames.skip(5).take(3)],
        AxisJoint.elbow,
        0,
      ),
      isNull,
    );
  });
}
