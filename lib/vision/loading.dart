import 'dart:collection';
import 'dart:math';

import 'biomechanics.dart';
import 'motion.dart';
import 'twin.dart';
import 'tracking.dart';

part 'heat.dart';

enum Setup {
  unknown('Unspecified / machine / bands'),
  pair('Two equal dumbbells • combined kg'),
  body('Body weight only • no assistance'),
  added('Added free weight • total kg');

  const Setup(this.label);
  final String label;
}

enum Role { primary, secondary, stabiliser }

enum Driver { main, hip, knee, brace, grip, elbow }

typedef Muscle = (String, Role, Driver);
const p = Role.primary, s = Role.secondary, t = Role.stabiliser;
const mainDrive = Driver.main,
    hipDrive = Driver.hip,
    kneeDrive = Driver.knee,
    brace = Driver.brace,
    grip = Driver.grip;
const anatomy = <Lift, List<Muscle>>{
  Lift.curl: [
    ('Biceps brachii', p, mainDrive),
    ('Brachialis', p, mainDrive),
    ('Brachioradialis', s, mainDrive),
    ('Wrist flexors', t, grip),
    ('Rotator cuff', t, brace),
  ],
  Lift.hammer: [
    ('Brachioradialis', p, mainDrive),
    ('Brachialis', p, mainDrive),
    ('Biceps brachii', s, mainDrive),
    ('Wrist extensors', t, grip),
    ('Rotator cuff', t, brace),
  ],
  Lift.push: [
    ('Pectoralis major', p, mainDrive),
    ('Triceps', p, mainDrive),
    ('Anterior deltoid', s, mainDrive),
    ('Serratus anterior', s, brace),
    ('Abdominals', t, brace),
    ('Glutes', t, brace),
  ],
  Lift.squat: [
    ('Quadriceps', p, kneeDrive),
    ('Gluteus maximus', p, hipDrive),
    ('Adductor magnus', s, hipDrive),
    ('Soleus', s, kneeDrive),
    ('Spinal erectors', t, brace),
    ('Abdominals', t, brace),
  ],
  Lift.lunge: [
    ('Quadriceps', p, kneeDrive),
    ('Gluteus maximus', p, hipDrive),
    ('Adductors', s, hipDrive),
    ('Soleus', s, kneeDrive),
    ('Gluteus medius', t, brace),
    ('Obliques', t, brace),
  ],
  Lift.press: [
    ('Anterior deltoid', p, mainDrive),
    ('Middle deltoid', p, mainDrive),
    ('Triceps', s, Driver.elbow),
    ('Upper trapezius', s, brace),
    ('Rotator cuff', t, brace),
    ('Abdominals', t, brace),
  ],
  Lift.lateral: [
    ('Middle deltoid', p, mainDrive),
    ('Supraspinatus', s, mainDrive),
    ('Upper trapezius', s, mainDrive),
    ('Rotator cuff', t, brace),
    ('Obliques', t, brace),
  ],
  Lift.deadlift: [
    ('Gluteus maximus', p, hipDrive),
    ('Hamstrings', p, hipDrive),
    ('Quadriceps', s, kneeDrive),
    ('Adductor magnus', s, hipDrive),
    ('Spinal erectors', t, brace),
    ('Finger flexors', t, grip),
    ('Latissimus dorsi', t, brace),
  ],
  Lift.pull: [
    ('Latissimus dorsi', p, mainDrive),
    ('Biceps brachii', s, mainDrive),
    ('Brachialis', s, mainDrive),
    ('Lower trapezius', s, brace),
    ('Finger flexors', t, grip),
    ('Rotator cuff', t, brace),
  ],
  Lift.plank: [
    ('Rectus abdominis', p, mainDrive),
    ('Obliques', p, mainDrive),
    ('Gluteus maximus', s, brace),
    ('Serratus anterior', s, brace),
    ('Rotator cuff', t, brace),
    ('Quadriceps', t, brace),
  ],
  Lift.bench: [
    ('Pectoralis major', p, mainDrive),
    ('Triceps', s, Driver.elbow),
    ('Anterior deltoid', s, mainDrive),
    ('Rotator cuff', t, brace),
  ],
  Lift.row: [
    ('Latissimus dorsi', p, mainDrive),
    ('Biceps brachii', s, Driver.elbow),
    ('Lower trapezius', s, mainDrive),
    ('Spinal erectors', t, brace),
  ],
  Lift.legExtension: [
    ('Quadriceps', p, mainDrive),
    ('Abdominals', s, brace),
    ('Obliques', t, brace),
  ],
  Lift.legCurl: [
    ('Hamstrings', p, mainDrive),
    ('Gastrocnemius', s, mainDrive),
    ('Abdominals', t, brace),
  ],
  Lift.calf: [
    ('Gastrocnemius', p, mainDrive),
    ('Soleus', s, mainDrive),
    ('Gluteus medius', t, brace),
  ],
  Lift.extension: [
    ('Triceps', p, mainDrive),
    ('Anconeus', s, mainDrive),
    ('Rotator cuff', t, brace),
    ('Abdominals', t, brace),
  ],
};

double moment(double kg, double arm) => kg * 9.81 * arm.abs();
double unit(double x) => x.clamp(0.0, 1.0);
double pushSupport(double elbow) => .69 + .06 * unit((170 - elbow) / 80);
double index(double demand, Role role) {
  final coefficient = switch (role) {
    Role.primary => 1.0,
    Role.secondary => .60,
    Role.stabiliser => .30,
  };
  return 100 * (1 - exp(-max(0, demand) * coefficient));
}

class Inputs {
  const Inputs(
    this.setup,
    this.kg,
    this.body,
    this.scale,
    this.plane, {
    this.twin = Twin.standard,
    this.height,
  });
  final Twin twin;
  final double? height;
  final Setup setup;
  final double? kg, body, scale;
  final bool plane;
  bool get paired =>
      setup == Setup.pair && kg != null && kg!.isFinite && kg! > 0;
  double? mass(Lift l) {
    if (handLift(l)) return paired ? kg : null;
    if (l == Lift.legCurl || l == Lift.legExtension) {
      // Unresisted shank and foot only. Machine lever and pad forces are unknown.
      return setup == Setup.body &&
              (kg == null || kg == 0) &&
              body != null &&
              body!.isFinite &&
              body! > 0
          ? body
          : null;
    }
    if (body == null || !body!.isFinite || body! <= 0) return null;
    if (setup == Setup.body && (kg == null || kg == 0) && l != Lift.deadlift) {
      return body;
    }
    if ((setup == Setup.added || paired) &&
        kg != null &&
        kg!.isFinite &&
        kg! > 0 &&
        l != Lift.push &&
        l != Lift.plank &&
        !(paired && l == Lift.pull)) {
      return body! + kg!;
    }
    return null;
  }
}

bool shoulderLoad(Lift l) =>
    l == Lift.lateral || l == Lift.press || l == Lift.bench || l == Lift.row;
bool handLift(Lift l) => const [
  Lift.curl,
  Lift.hammer,
  Lift.lateral,
  Lift.press,
  Lift.bench,
  Lift.row,
  Lift.extension,
].contains(l);

class SideLoad {
  SideLoad(this.progress, this.drives, this.torque, this.quality);
  final double progress, quality;
  final Map<Driver, double> drives;
  final double? torque;
}

SideLoad? estimate(Features f, Lift l, Inputs input) {
  final q = f.quality(l), mass = input.mass(l);
  if (mass == null || q < .60 || !f.matches(l, false, false)) return null;
  final progress = l.timed
      ? 1.0
      : unit((f.value(l) - l.home) / (l.target - l.home));
  double drive, hip = 0, knee = 0, stability, grasp, elbow = 0;
  double? torque;
  if (handLift(l)) {
    final pivot = shoulderLoad(l) ? f.shoulder : f.elbow;
    final dx = (f.wrist.x - pivot.x).abs();
    final reach = shoulderLoad(l)
        ? xy(f.shoulder).distanceTo(xy(f.elbow)) +
              xy(f.elbow).distanceTo(xy(f.wrist))
        : xy(f.elbow).distanceTo(xy(f.wrist));
    if (reach < .035) return null;
    final ratio = unit(dx / reach);
    // Per-hand external mass relative to a 5 kg display reference.
    drive = mass / 10 * ratio * input.twin.lever(shoulderLoad(l), input.height);
    if (l == Lift.press || l == Lift.bench || l == Lift.row) {
      final forearm = xy(f.elbow).distanceTo(xy(f.wrist));
      if (forearm < .035) return null;
      elbow =
          mass /
          10 *
          input.twin.lever(false, input.height) *
          unit((f.wrist.x - f.elbow.x).abs() / forearm);
    }
    stability = mass / 10 * (.3 + .4 * ratio);
    grasp = mass / 10;
    if (input.plane && input.scale != null && input.scale! > 0 && q >= .75) {
      torque = moment(mass / 2, dx * input.scale!);
    }
  } else {
    final ratio = mass / 70;
    if (l == Lift.squat || l == Lift.lunge || l == Lift.deadlift) {
      if (!f.hinge.isFinite || !f.knee.isFinite) return null;
      final trunk = unit((f.shoulder.x - f.hip.x).abs() / f.length);
      final shin = unit((f.j(25).x - f.ankle.x).abs() / f.length);
      hip = ratio * (.7 * unit((175 - f.hinge) / 95) + .6 * trunk);
      knee = ratio * (.75 * unit((175 - f.knee) / 90) + .5 * shin);
      drive = max(hip, knee);
    } else if (l == Lift.legExtension || l == Lift.legCurl) {
      final shin = xy(f.j(25)).distanceTo(xy(f.ankle));
      if (shin < .05) return null;
      drive = ratio * unit((f.ankle.x - f.j(25).x).abs() / shin);
    } else if (l == Lift.calf) {
      final foot = xy(f.j(31)).distanceTo(xy(f.ankle));
      if (foot < .035) return null;
      drive = ratio * unit((f.j(31).x - f.ankle.x).abs() / foot);
    } else if (l == Lift.push) {
      drive = ratio * pushSupport(f.arm) * (.5 + progress);
    } else if (l == Lift.pull) {
      drive = ratio * (.4 + .75 * sin(unit((180 - f.arm) / 180) * pi));
    } else {
      drive = ratio * unit((f.shoulder.x - f.ankle.x).abs() / (3 * f.length));
    }
    stability = .4 * ratio + .45 * drive;
    grasp = l == Lift.deadlift ? input.kg! / 40 : ratio;
  }
  return SideLoad(
    progress,
    {
      Driver.main: drive,
      Driver.elbow: elbow,
      Driver.brace: stability,
      Driver.grip: grasp,
      Driver.knee: knee,
      Driver.hip: hip,
    },
    torque,
    q,
  );
}

class Summary {
  double peak = 0, integral = 0;
  void add(double value, double dt) {
    peak = max(peak, value);
    integral += dt * value;
  }
}

class LoadSet {
  LoadSet(this.lift);
  Map<String, List<int>> heat = const {};
  double pairedRun = 0;
  final Lift lift;
  final groups = <String, Summary>{}, phases = <String, Summary>{};
  final duration = <String, double>{};
  double seconds = 0, quality = 0, left = 0, right = 0, pairedSeconds = 0;
  final phaseTotals = <String, Map<String, double>>{};
  final matched = <String, List<double>>{};
  final moments = [Range(), Range()];
  final trend = <double>[];
  double? current, previous;
  int? last, lastPlot;
  String phase = 'Waiting';
  int mask = 0;
  void gap() {
    heat = const {};
    pairedRun = 0;
    last = null;
    previous = current = null;
    mask = 0;
  }

  void add(Tracking frame, int ms, Inputs input) {
    if (!frame.visible || !(frame.light >= 48 && frame.light <= 222)) {
      gap();
      return;
    }
    final sides = [
      for (int i = 0; i < 2; i++) estimate(Features(frame, i), lift, input),
    ];
    final valid = sides.whereType<SideLoad>().toList();
    if (valid.isEmpty) {
      gap();
      return;
    }
    final bits = (sides[0] == null ? 0 : 1) + (sides[1] == null ? 0 : 2);
    final dt = last == null ? 0.0 : (ms - last!) / 1000;
    final pos = valid.map((e) => e.progress).reduce(max);
    final delta = pos - (previous ?? pos);
    final continuous = dt > 0 && dt <= .35 && mask == bits;
    mask = bits;
    previous = pos;
    last = ms;
    // Exclude resting end ranges. A supported plank is itself a loaded hold.
    final active =
        lift.timed ||
        pos > .06 ||
        lift == Lift.pull ||
        lift == Lift.push ||
        lift == Lift.press;
    heat = const {};
    // Suppress fast jumps in normalized excursion instead of boosting demand.
    if (!continuous || !active || delta.abs() / dt > 12) {
      pairedRun = 0;
      current = null;
      return;
    }
    phase = lift.timed || delta.abs() < .09 * dt
        ? 'Hold'
        : delta > 0
        ? lift.outward
        : lift.inward;
    seconds += dt;
    quality += dt * valid.map((e) => e.quality).reduce(min);
    final paired =
        sides.every((v) => v?.torque != null) &&
        sides[0]!.torque! + sides[1]!.torque! > 1;
    pairedRun = paired ? pairedRun + dt : 0;
    heat = {};
    double main = 0;
    for (final (name, role, driver) in anatomy[lift]!) {
      final score = valid
          .map((e) => index(e.drives[driver]!, role))
          .reduce(max);
      heat[name] =
          pairedRun >= .999999 &&
              (driver == Driver.main || driver == Driver.elbow)
          ? [
              for (final side in sides)
                index(side!.drives[driver]!, role).round(),
            ]
          : [score.round()];
      groups.putIfAbsent(name, Summary.new).add(score, dt);
      final totals = phaseTotals.putIfAbsent(name, () => {});
      totals[phase] = (totals[phase] ?? 0) + dt * score;
      if (role == Role.primary) main = max(main, score);
    }
    current = main;
    phases.putIfAbsent(phase, Summary.new).add(main, dt);
    duration[phase] = (duration[phase] ?? 0) + dt;
    if (lastPlot == null || ms - lastPlot! >= 100) {
      trend.add(main);
      lastPlot = ms;
      if (trend.length > 180) trend.removeAt(0);
    }
    for (int i = 0; i < 2; i++) {
      final m = sides[i]?.torque;
      if (m != null) moments[i].add(m);
    }
    final a = sides[0]?.torque, b = sides[1]?.torque;
    if (a != null && b != null) {
      left += a * dt;
      right += b * dt;
      pairedSeconds += dt;
      for (final (name, role, driver) in anatomy[lift]!) {
        if (driver != Driver.main && driver != Driver.elbow) continue;
        final sums = matched.putIfAbsent(name, () => [0.0, 0.0]);
        for (int i = 0; i < 2; i++) {
          sums[i] += dt * index(sides[i]!.drives[driver]!, role);
        }
      }
    }
  }

  Report report(Inputs inputs, bool manual) {
    final ok = seconds >= .3;
    final both =
        inputs.scale != null &&
        inputs.plane &&
        pairedSeconds >= .999999 &&
        (left + right) / pairedSeconds > 1;
    final reason = inputs.mass(lift) == null
        ? (handLift(lift)
              ? 'Confirm two equal dumbbells and enter their combined mass.'
              : 'Check body weight and setup. This variation may be unsupported.')
        : 'More visible, loaded movement is required.';
    return {
      'lift': lift.name,
      'setup': inputs.setup.label,
      'seconds': ok ? seconds : null,
      'reason': ok ? null : reason,
      'groups': [
        for (final (name, role, _) in anatomy[lift]!)
          [
            name,
            role.name,
            if (ok) groups[name]!.integral / seconds else null,
            if (ok) groups[name]!.peak else null,
            !ok
                ? 'Unavailable'
                : role == Role.primary &&
                      manual &&
                      quality / seconds >= .8 &&
                      handLift(lift) &&
                      inputs.plane &&
                      inputs.scale != null
                ? 'Moderate'
                : 'Low',
          ],
      ],
      'byMuscle': {
        if (ok)
          for (final e in phaseTotals.entries)
            e.key: {
              for (final a in e.value.entries)
                a.key: a.value / duration[a.key]!,
            },
      },
      'phases': [
        if (ok)
          for (final e in phases.entries)
            [
              e.key,
              duration[e.key],
              e.value.integral / duration[e.key]!,
              e.value.peak,
            ],
      ],
      'trend': ok ? trend.toList() : <double>[],
      'joint': shoulderLoad(lift) ? 'Shoulder' : 'Elbow',
      'moments': [
        for (final m in moments)
          ok && inputs.scale != null && inputs.plane ? m.high : null,
      ],
      'sides': {
        if (both)
          for (final e in matched.entries)
            e.key: [for (final v in e.value) v / pairedSeconds],
      },
      'paired': both
          ? [
              left / pairedSeconds,
              right / pairedSeconds,
              100 * (left - right) / (left + right),
            ]
          : null,
    };
  }
}

// Replay the start of the first repetition when automatic recognition settles.
class LoadEngine {
  LoadEngine({this.retain = false});
  final bool retain;
  late HeatTape tape = HeatTape(retain: retain);
  LoadSet? set;
  final pending = Queue<(Tracking, int)>();
  void gap() {
    pending.clear();
    set?.gap();
    tape.gap();
  }

  void add(
    Tracking p,
    int ms,
    Lift? lift,
    Inputs input, {
    int reps = 0,
    String? cue,
  }) {
    if (lift == null) {
      tape.live = p.visible ? HeatFrame.capture(p, ms, null) : null;
      pending.add((p, ms));
      while (pending.length > 360 || ms - pending.first.$2 > 12000) {
        pending.removeFirst();
      }
      return;
    }
    if (set?.lift != lift) {
      set = LoadSet(lift);
      tape = HeatTape(retain: retain);
    }
    for (final (points, time) in pending) {
      set!.add(points, time, input);
      tape.add(points, time, set!, 0);
    }
    pending.clear();
    set!.add(p, ms, input);
    tape.add(p, ms, set!, reps, cue);
  }
}
