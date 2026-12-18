import 'dart:math';

import 'tracking.dart';

enum Metric { elbow, knee, shoulder, hip, ankle, hold }

enum Pattern {
  curl,
  push,
  legs,
  overhead,
  raise,
  hinge,
  plank,
  extension,
  bench,
  row,
  seated,
  prone,
  calf,
}

// Stable enum names are persisted in SQLite. Each row supplies the two
// endpoints, the posture predicate and the phase labels for a movement.
enum Lift {
  squat(
    'Squat',
    'Quadriceps',
    'Glutes',
    Metric.knee,
    Pattern.legs,
    155,
    112,
    'Descending',
    'Standing up',
  ),
  curl(
    'Biceps curl',
    'Biceps',
    'Forearms',
    Metric.elbow,
    Pattern.curl,
    148,
    80,
    'Curling',
    'Lowering',
  ),
  hammer(
    'Hammer curl',
    'Forearms',
    'Biceps',
    Metric.elbow,
    Pattern.curl,
    148,
    80,
    'Curling',
    'Lowering',
  ),
  push(
    'Push-up',
    'Chest',
    'Triceps',
    Metric.elbow,
    Pattern.push,
    150,
    105,
    'Descending',
    'Pressing up',
  ),
  lunge(
    'Lunge',
    'Glutes',
    'Quadriceps',
    Metric.knee,
    Pattern.legs,
    150,
    115,
    'Descending',
    'Driving up',
  ),
  press(
    'Shoulder press',
    'Shoulders',
    'Triceps',
    Metric.elbow,
    Pattern.overhead,
    100,
    152,
    'Pressing',
    'Lowering',
  ),
  lateral(
    'Lateral raise',
    'Shoulders',
    'Back',
    Metric.shoulder,
    Pattern.raise,
    28,
    76,
    'Raising',
    'Lowering',
  ),
  deadlift(
    'Deadlift',
    'Hamstrings',
    'Glutes',
    Metric.hip,
    Pattern.hinge,
    156,
    115,
    'Hinging',
    'Standing up',
  ),
  pull(
    'Pull-up',
    'Back',
    'Biceps',
    Metric.elbow,
    Pattern.overhead,
    150,
    95,
    'Pulling',
    'Lowering',
  ),
  plank(
    'Plank',
    'Core',
    'Shoulders',
    Metric.hold,
    Pattern.plank,
    0,
    0,
    'Holding',
    'Rest',
  ),
  bench(
    'Bench press',
    'Chest',
    'Triceps',
    Metric.elbow,
    Pattern.bench,
    150,
    105,
    'Lowering',
    'Pressing',
  ),
  row(
    'Bent-over row',
    'Back',
    'Biceps',
    Metric.elbow,
    Pattern.row,
    148,
    96,
    'Rowing',
    'Lowering',
  ),
  legExtension(
    'Seated leg extension',
    'Quadriceps',
    'Core support',
    Metric.knee,
    Pattern.seated,
    108,
    153,
    'Extending',
    'Lowering',
  ),
  legCurl(
    'Prone leg curl',
    'Hamstrings',
    'Calves',
    Metric.knee,
    Pattern.prone,
    155,
    108,
    'Curling',
    'Lowering',
  ),
  calf(
    'Calf raise',
    'Calves',
    'Soleus',
    Metric.ankle,
    Pattern.calf,
    101,
    117,
    'Rising',
    'Lowering',
  ),
  extension(
    'Triceps extension',
    'Triceps',
    'Shoulders',
    Metric.elbow,
    Pattern.extension,
    150,
    85,
    'Bending',
    'Extending',
  );

  const Lift(
    this.title,
    this.primary,
    this.secondary,
    this.metric,
    this.pattern,
    this.home,
    this.target,
    this.outward,
    this.inward,
  );
  final String title, primary, secondary, outward, inward;
  final Metric metric;
  final Pattern pattern;
  final double home, target;
  String get joint => switch (metric) {
    Metric.elbow => 'Elbow',
    Metric.knee => 'Knee',
    Metric.shoulder => 'Shoulder',
    Metric.hip => 'Hip',
    Metric.hold => 'Hold',
    Metric.ankle => 'Ankle',
  };
  String get view => switch (this) {
    Lift.lateral ||
    Lift.press ||
    Lift.pull => 'Front • show both hands overhead',
    Lift.calf => 'Side • include heels and toes',
    Lift.bench => 'Side • include bench, shoulders and wrists',
    Lift.row => 'Side • show inclined torso and both weights',
    Lift.legExtension => 'Side • show seated hip, knee and ankle',
    Lift.legCurl => 'Side • lie face down, feet in view',
    Lift.curl || Lift.hammer => 'Diagonal • keep hands and elbows visible',
    Lift.extension => 'Side • include hands above head',
    _ => 'Side • keep shoulders to feet visible',
  };
  bool get timed => metric == Metric.hold;
}

double bend(Joint a, Joint b, Joint c) {
  final u = Point(a.x - b.x, a.y - b.y), v = Point(c.x - b.x, c.y - b.y);
  if (u.magnitude < .018 || v.magnitude < .018) return double.nan;
  return acos(
        ((u.x * v.x + u.y * v.y) / (u.magnitude * v.magnitude)).clamp(-1, 1),
      ) *
      180 /
      pi;
}

// Extract features once per side. All distances use the padded image space.
class Features {
  Features(this.p, this.side);
  final Tracking p;
  final int side;
  Joint j(int i) => p.joints[i + side];
  bool has(List<int> ids) => ids.every((i) => p.seen(i + side));
  late final shoulder = j(11),
      elbow = j(13),
      wrist = j(15),
      hip = j(23),
      ankle = j(27);
  late final length = Point(hip.x - shoulder.x, hip.y - shoulder.y).magnitude;
  late final vertical = (hip.y - shoulder.y) / length;
  late final arm = bend(shoulder, elbow, wrist),
      knee = bend(hip, j(25), ankle),
      hinge = bend(shoulder, hip, j(25)),
      raise = bend(hip, shoulder, elbow);
  late final straight = has([25, 27]) && knee > 145 && hinge > 145;
  late final horizontal = vertical.abs() < .53 && straight;
  // Resolve ankle separation along the body's forward axis. Camera depth
  // alone also includes stance width when the athlete turns sideways.
  double? get stride {
    if (![23, 24, 27, 28].every(p.seen)) return null;
    final a = p.joints[23],
        b = p.joints[24],
        left = p.joints[27],
        right = p.joints[28];
    final x = b.wx - a.wx, z = b.wz - a.wz;
    final width = sqrt(x * x + z * z);
    if (!width.isFinite || width < .08) return null;
    return ((right.wx - left.wx) * z - (right.wz - left.wz) * x).abs() / width;
  }

  bool stance(Lift l) {
    final forward = stride;
    if (forward == null || !forward.isFinite) return false;
    return l == Lift.lunge ? forward > .42 : forward < .34;
  }

  // Thumb-to-pinky orientation is a weak grip cue. Abstain on foreshortening.
  Lift? get grip {
    if (!has([17, 21])) return null;
    final dx = (j(21).x - j(17).x).abs(), dz = (j(21).wz - j(17).wz).abs();
    if (dx > .085 * length && dz < .04) return Lift.curl;
    if (dx < .055 * length && dz > .045) return Lift.hammer;
    return null;
  }

  double value(Lift l) => switch (l.metric) {
    Metric.elbow => arm,
    Metric.knee => knee,
    Metric.ankle => bend(j(25), ankle, j(31)),
    Metric.hip => hinge,
    Metric.shoulder => raise,
    Metric.hold => hinge,
  };
  double quality(Lift l) {
    final ids = switch (l.pattern) {
      Pattern.calf => [11, 23, 25, 27, 29, 31],
      Pattern.seated || Pattern.prone || Pattern.legs => [11, 23, 25, 27],
      Pattern.hinge => [11, 23, 25, 27, 15],
      Pattern.plank || Pattern.push => [11, 13, 15, 23, 25, 27],
      _ => [11, 13, 15, 23],
    };
    if (!has(ids) || length < .055 || !value(l).isFinite) return 0;
    return ids.map((i) => j(i).score).reduce(min);
  }

  bool matches(Lift l, bool peak, bool manual) {
    final upright = vertical > .68;
    return switch (l.pattern) {
      Pattern.bench =>
        vertical.abs() < .43 && wrist.y < shoulder.y && wrist.y < elbow.y,
      Pattern.row =>
        vertical.abs() < .6 &&
            (vertical > .13 || !straight) &&
            wrist.y > shoulder.y &&
            elbow.y > wrist.y - length * 1.15 &&
            (!peak || elbow.y < wrist.y),
      Pattern.seated =>
        upright &&
            hinge < 125 &&
            (j(25).y - hip.y).abs() < length * .44 &&
            (j(25).x - hip.x).abs() > length * .36,
      Pattern.prone =>
        vertical.abs() < .4 &&
            hinge > 145 &&
            (!peak || ankle.y < j(25).y - .32 * length),
      Pattern.calf =>
        upright &&
            knee > 153 &&
            (j(31).x - j(29).x).abs() > length * .18 &&
            (!peak || j(29).y < j(31).y - length * .06),
      Pattern.curl =>
        upright && elbow.y > shoulder.y + length * .26 && raise < 50,
      Pattern.push => horizontal && wrist.y > shoulder.y,
      Pattern.legs => vertical > .35 && (!peak || manual || stance(l)),
      Pattern.hinge =>
        wrist.y > hip.y - .12 * length &&
            (!peak || (vertical < .82 && knee > 115)),
      Pattern.raise =>
        upright &&
            arm > 130 &&
            (!peak || (elbow.x - shoulder.x).abs() > .26 * length),
      Pattern.overhead => upright && wrist.y < shoulder.y + .14 * length,
      Pattern.extension => upright && elbow.y < shoulder.y,
      Pattern.plank =>
        horizontal &&
            elbow.y > shoulder.y &&
            (arm > 150 ||
                (arm > 65 &&
                    arm < 120 &&
                    (wrist.y - elbow.y).abs() < length * .35)),
    };
  }
}
