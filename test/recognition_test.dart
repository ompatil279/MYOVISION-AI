import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';
import 'package:myovision/vision/tracking.dart';

// Synthetic normalized landmarks with independent endpoint positions.
Tracking sample(Lift l, bool bent, {bool grip = true}) {
  final a = List<Joint>.filled(33, (x: 0, y: 0, wx: 0, wy: 0, wz: 0, score: 0));
  void put(int i, double x, double y, [double z = 0]) {
    a[i] = (x: x, y: y, wx: 0, wy: 0, wz: z, score: .95);
  }

  final y = l == Lift.pull ? (bent ? .27 : .43) : .25;
  put(11, .4, y);
  put(23, .4, y + .22);
  switch (l.pattern) {
    case Pattern.curl:
      put(13, .4, .40);
      put(15, bent ? .50 : .4, bent ? .29 : .54);
      if (grip) {
        put(17, .5, .3);
        put(21, l == Lift.curl ? .55 : .5, .3, l == Lift.curl ? 0 : .08);
      }
    case Pattern.legs:
      if (bent) {
        put(11, .37, .39);
        put(23, .4, .61);
      }
      put(25, bent ? .55 : .4, bent ? .61 : .66);
      put(27, bent ? .55 : .4, .85);
      // Side view. Pelvis and lateral stance point along depth.
      put(24, .4, bent ? .61 : .47, .25);
      put(28, l == Lift.lunge ? .15 : .58, .85, .50);
      final foot = a[28];
      a[28] = (
        x: foot.x,
        y: foot.y,
        wx: l == Lift.lunge ? -.65 : .02,
        wy: 0,
        wz: foot.wz,
        score: foot.score,
      );
    case Pattern.hinge:
      if (bent) put(11, .60, .41);
      put(25, .4, .65);
      put(27, .4, .85);
      put(15, .55, .64);
    case Pattern.raise:
      put(13, bent ? .55 : .4, bent ? .25 : .4);
      put(15, bent ? .70 : .4, bent ? .25 : .55);
    case Pattern.push:
    case Pattern.plank:
      final h = bent ? .6 : .45;
      put(11, .2, h);
      put(23, .42, h);
      put(25, .60, h);
      put(27, .8, h);
      put(13, bent ? .32 : .2, bent ? .65 : .59);
      put(15, .2, .74);
    case Pattern.overhead:
      final straight = l == Lift.press ? bent : !bent;
      put(13, straight ? .4 : .54, straight ? y - .12 : y);
      put(15, .4, l == Lift.pull ? .14 : (straight ? .01 : .14));
    case Pattern.bench:
      put(11, .28, .55);
      put(23, .51, .55);
      put(13, bent ? .40 : .28, bent ? .56 : .41);
      put(15, bent ? .4 : .28, bent ? .41 : .26);
    case Pattern.row:
      put(11, .28, .37);
      put(23, .51, .47);
      put(13, bent ? .43 : .28, bent ? .36 : .52);
      put(15, bent ? .41 : .28, bent ? .51 : .67);
    case Pattern.seated:
      put(25, .60, .47);
      put(27, bent ? .8 : .6, bent ? .49 : .67);
    case Pattern.prone:
      put(11, .18, .55);
      put(23, .4, .55);
      put(25, .6, .55);
      put(27, bent ? .6 : .8, bent ? .35 : .55);
    case Pattern.calf:
      put(11, .4, bent ? .21 : .25);
      put(23, .4, bent ? .43 : .47);
      put(25, .4, bent ? .62 : .66);
      put(27, .4, bent ? .81 : .85);
      put(29, .37, bent ? .81 : .86);
      put(31, .48, .86);
    case Pattern.extension:
      put(13, .4, .12);
      put(15, bent ? .53 : .4, bent ? .15 : .015);
  }
  return Tracking(a, 1, 100);
}

void main() {
  for (final lift in Lift.values.where((l) => !l.timed)) {
    test('${lift.title} completes two cycles without counting holds', () {
      final e = ExerciseEngine();
      int ms = 0;
      void frames(bool bent, int n) {
        for (int i = 0; i < n; i++) {
          e.update(sample(lift, bent), ms += 80);
        }
      }

      frames(false, 5);
      frames(true, 6);
      expect(e.reps, 0);
      frames(false, 6);
      expect(e.selected, lift);
      expect(e.reps, 1);
      frames(true, 6);
      frames(false, 5);
      expect(e.reps, 2);
    });
  }
  test('Foot spacing is measured forward, with a gap for ambiguous stance', () {
    for (final turned in [true, false]) {
      for (final step in [0.0, .38, .64]) {
        final p = sample(Lift.squat, true);
        void world(int i, double across, double forward) {
          final q = p.joints[i];
          p.joints[i] = (
            x: q.x,
            y: q.y,
            wx: turned ? forward : across,
            wy: 0,
            wz: turned ? across : -forward,
            score: q.score,
          );
        }

        world(24, .24, 0);
        world(28, .58, step);
        final f = Features(p, 0);
        expect(f.stride, closeTo(step, .00001));
        expect(f.stance(Lift.squat), step == 0);
        expect(f.stance(Lift.lunge), step == .64);
        world(24, 0, 0);
        expect(f.stride, isNull);
      }
    }
  });
  test('ambiguous grip retains the first rep on manual confirmation', () {
    final e = ExerciseEngine();
    int ms = 0;
    for (final b in [false, true, false]) {
      for (int i = 0; i < 5; i++) {
        e.update(sample(Lift.curl, b, grip: false), ms += 80);
      }
    }
    expect(e.selected, isNull);
    expect(e.confidence, lessThan(.71));
    e.choose(Lift.hammer);
    expect(e.reps, 1);
  });
  test('plank accumulates visible time only and never reps', () {
    final e = ExerciseEngine();
    for (int i = 0; i <= 30; i++) {
      e.update(sample(Lift.plank, false), 100 * i);
    }
    expect(e.selected, Lift.plank);
    expect(e.holdMs, 3000);
    expect(e.reps, 0);
    e.update(Tracking([], 1, 0), 3100);
    e.update(sample(Lift.plank, false), 5000);
    expect(e.holdMs, 3000);
  });
  test('tracking gap cancels a partial rep', () {
    final e = ExerciseEngine(Lift.squat);
    for (int i = 0; i < 8; i++) {
      e.update(sample(Lift.squat, i >= 4), i * 100);
    }
    expect(e.degrees, closeTo(90, .1));
    for (int i = 0; i < 4; i++) {
      e.update(sample(Lift.squat, false), 2000 + i * 100);
    }
    expect(e.reps, 0);
    e.update(Tracking([], 1, 0), 2500);
    expect(e.degrees, isNull);
  });
  test('rest expiry, restart and skip use elapsed time', () {
    final r = RestTimer()..start(200);
    expect(r.remaining(201), 60);
    expect(r.remaining(60200), 0);
    r.seconds = 90;
    r.start(70000);
    expect(r.remaining(80000), 80);
    r.skip();
    expect(r.remaining(80001), 0);
  });

  test('both arms completing together count once', () {
    final e = ExerciseEngine();
    for (int i = 0; i < 15; i++) {
      final p = sample(Lift.lateral, i >= 5 && i < 10);
      for (final n in [11, 13, 15, 23]) {
        p.joints[n + 1] = p.joints[n];
      }
      e.update(p, i * 80);
    }
    expect(e.selected, Lift.lateral);
    expect(e.reps, 1);
  });
  test('partial and static curls cannot count, phases follow the return', () {
    final e = ExerciseEngine(Lift.curl);
    final mid = sample(Lift.curl, false);
    mid.joints[15] = (x: .54, y: .43, wx: 0, wy: 0, wz: 0, score: .95);
    int time = 0;
    void feed(Tracking p) {
      for (int i = 0; i < 5; i++) {
        e.update(p, time += 75);
      }
    }

    final home = sample(Lift.curl, false);
    feed(home);
    feed(mid);
    expect(e.phase, 'Curling');
    feed(home);
    expect(e.reps, 0);
    feed(sample(Lift.curl, true));
    feed(mid);
    expect(e.phase, 'Lowering');
    feed(home);
    expect(e.reps, 1);
    feed(home);
    expect(e.reps, 1);
  });
  test('an extended push-up hold can resolve to push-ups', () {
    final e = ExerciseEngine();
    for (int i = 0; i < 40; i++) {
      e.update(sample(Lift.push, i >= 30 && i < 35), i * 100);
    }
    expect(e.selected, Lift.push);
    expect(e.reps, 1);
  });
}
