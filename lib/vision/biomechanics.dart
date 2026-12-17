import 'dart:math';

import 'tracking.dart';
import 'motion.dart';

typedef XY = Point<double>;
typedef Report = Map<String, dynamic>;
typedef Chain = (int, int, int);
const chains = <String, Chain>{
  'Shoulder': (23, 11, 13),
  'Elbow': (11, 13, 15),
  'Hip': (11, 23, 25),
  'Knee': (23, 25, 27),
  'Ankle': (25, 27, 31),
};
const segments = {
  'Upper arm': (11, 13),
  'Forearm': (13, 15),
  'Thigh': (23, 25),
  'Shin': (25, 27),
  'Torso': (11, 23),
};
double deg(double x) => x * 180 / pi;
double wrap(double d) => (d + 180) % 360 - 180;
XY xy(Joint j) => Point(j.x, j.y);
double distance3(Joint a, Joint b) =>
    sqrt(pow(a.wx - b.wx, 2) + pow(a.wy - b.wy, 2) + pow(a.wz - b.wz, 2));
double? yaw(Joint a, Joint b) {
  final x = b.wx - a.wx, z = b.wz - a.wz;
  return x * x + z * z < .0025 ? null : deg(atan2(z, x));
}

// Analytical two-link inverse kinematics. The end-effector distance and
// calibrated link lengths determine the included joint angle.
double? inverseAngle(double a, double b, double reach) {
  if (!a.isFinite ||
      !b.isFinite ||
      !reach.isFinite ||
      min(a, b) < .03 ||
      reach < 0 ||
      reach > 1.1 * (a + b) ||
      reach < (a - b).abs() - .03) {
    return null;
  }
  return deg(
    acos(((a * a + b * b - reach * reach) / (2 * a * b)).clamp(-1, 1)),
  );
}

double median(List<double> xs) {
  final v = xs.toList()..sort();
  return (v[(v.length - 1) ~/ 2] + v[v.length ~/ 2]) / 2;
}

class Calibration {
  final samples = <List<double>>[];
  List<double>? baseline;
  bool get ready => baseline != null;
  void add(Tracking p) {
    if (ready) return;
    final j = p.joints;
    if (![0, ...Tracking.key].every(p.seen)) {
      samples.clear();
      return;
    }
    final span = (j[27].y + j[28].y) / 2 - j[0].y;
    final values = [
      span,
      for (final s in [0, 1])
        for (final (a, b) in [(11, 13), (13, 15), (23, 25), (25, 27)])
          distance3(j[a + s], j[b + s]),
    ];
    if (span < .35 ||
        values.any((x) => !x.isFinite || x < .06 || x > 1) ||
        [0, 1].any(
          (s) =>
              !(bend(j[23 + s], j[25 + s], j[27 + s]) > 155 &&
                  bend(j[11 + s], j[13 + s], j[15 + s]) > 145),
        )) {
      samples.clear();
      return;
    }
    if (samples.isNotEmpty && (span - samples.first.first).abs() > .03) {
      samples.clear();
    }
    samples.add(values);
    if (samples.length == 15) {
      baseline = List.generate(
        values.length,
        (i) => median(samples.map((v) => v[i]).toList()),
      );
    }
  }

  // Assumes nose-to-ankle span is approximately 85% of standing height.
  double? scale(double? cm) =>
      !ready || cm == null ? null : .85 * cm / 100 / baseline!.first;
  double? solve(String joint, int side, double reach) {
    if (!ready || !(joint == 'Elbow' || joint == 'Knee')) return null;
    final i = 1 + 4 * side + (joint == 'Knee' ? 2 : 0);
    return inverseAngle(baseline![i], baseline![i + 1], reach);
  }
}

class Range {
  double? low, high, last;
  void add(double x) {
    if (!x.isFinite) return;
    last = x;
    low = min(low ?? x, x);
    high = max(high ?? x, x);
  }

  double? get span => low == null ? null : high! - low!;
}

class JointStats {
  final angles = Range(), ik = Range(), omega = Range();
  double? previous;
  void add(double angle, double? dt) {
    angles.add(angle);
    if (dt != null && previous != null) omega.add((angle - previous!) / dt);
    previous = angle;
  }
}

class PathStats {
  final speed = Range(), acceleration = Range();
  final trail = <XY>[];
  XY? previous, velocity;
  double? interval;
  double distance = 0;
  void gap() {
    previous = velocity = null;
    interval = null;
  }

  void add(XY pos, double? dt) {
    if (dt == null) gap();
    if (previous != null && dt != null) {
      final delta = pos - previous!;
      distance += delta.magnitude;
      final v = delta * (1 / dt);
      speed.add(v.magnitude);
      if (velocity != null) {
        acceleration.add((v - velocity!).magnitude * 2 / (dt + interval!));
      }
      velocity = v;
      interval = dt;
    } else {
      trail.clear();
    }
    previous = pos;
    trail.add(pos);
    if (trail.length > 120) trail.removeAt(0);
  }
}

double? consistency(List<double> intervals) {
  if (intervals.length < 2) return null;
  final avg = intervals.reduce((a, b) => a + b) / intervals.length;
  if (avg <= 0) return null;
  final variance =
      intervals.fold<double>(0, (a, v) => a + (v - avg) * (v - avg)) /
      intervals.length;
  return 100 * (1 - sqrt(variance) / avg).clamp(0.0, 1.0);
}

class Biomechanics {
  final Calibration calibration;
  final double? height;
  Biomechanics(this.calibration, this.height);
  final joints = <String, JointStats>{};
  final paths = <String, PathStats>{};
  final turns = <String, Range>{}, differences = <String, Range>{};
  final lean = Range(), rotation = Range();
  final intervals = <double>[];
  int? last, repAt;
  int frames = 0, reps = 0;
  final brightness = Range(), spacing = Range();
  double? aspect;
  final headings = <String, double>{};
  void gap() {
    last = repAt = null;
    headings.clear();
    for (final a in joints.values) {
      a.previous = null;
    }
    for (final p in paths.values) {
      p.gap();
    }
  }

  void add(Tracking p, int ms, int count) {
    if (!p.visible) {
      gap();
      return;
    }
    if (last != null && ms <= last!) return;
    if (aspect != p.aspect || last != null && ms - last! > 350) gap();
    aspect = p.aspect;
    final dt = last == null ? null : (ms - last!) / 1000;
    last = ms;
    frames++;
    brightness.add(p.light);
    if (dt != null) spacing.add(dt * 1000);
    if (count != reps) {
      if (count == reps + 1 && repAt != null) {
        intervals.add((ms - repAt!) / 1000);
      }
      repAt = ms;
      reps = count;
    }
    final j = p.joints;
    bool ok(int i) => p.seen(i) && j[i].score >= .55;
    for (final entry in chains.entries) {
      final (a, b, c) = entry.value;
      final values = <double>[];
      for (int s = 0; s < 2; s++) {
        final key = '${entry.key} ${s == 0 ? "L" : "R"}';
        final stats = joints.putIfAbsent(key, JointStats.new);
        final angle = [a + s, b + s, c + s].every(ok)
            ? bend(j[a + s], j[b + s], j[c + s])
            : double.nan;
        if (!angle.isFinite) {
          stats.previous = null;
          continue;
        }
        stats.add(angle, dt);
        values.add(angle);
        final ik = calibration.solve(
          entry.key,
          s,
          distance3(j[a + s], j[c + s]),
        );
        if (ik != null) stats.ik.add(ik);
      }
      if (values.length == 2) {
        differences
            .putIfAbsent(entry.key, Range.new)
            .add((values.first - values.last).abs());
      }
    }
    for (int s = 0; s < 2; s++) {
      final side = s == 0 ? 'L' : 'R';
      for (final e in {'Wrist': 15, 'Hip': 23, 'Ankle': 27}.entries) {
        final path = paths.putIfAbsent('${e.key} $side', PathStats.new);
        if (ok(e.value + s)) {
          path.add(xy(j[e.value + s]), dt);
        } else {
          path.gap();
        }
      }
      for (final e in segments.entries) {
        final (a, b) = e.value;
        final key = '${e.key} $side';
        if (!ok(a + s) || !ok(b + s)) {
          headings.remove(key);
          continue;
        }
        final d = xy(j[b + s]) - xy(j[a + s]);
        if (d.magnitude < .018) {
          headings.remove(key);
          continue;
        }
        final h = deg(atan2(d.y, d.x)), prior = headings[key];
        if (prior != null) {
          turns.putIfAbsent(key, Range.new).add(wrap(h - prior).abs() / dt!);
        }
        headings[key] = h;
      }
    }
    if ([11, 12, 23, 24].every(ok)) {
      final axis = (xy(j[23]) + xy(j[24]) - xy(j[11]) - xy(j[12])) * .5;
      if (axis.magnitude > .04) lean.add(deg(atan2(axis.x, axis.y)).abs());
      final shoulders = yaw(j[11], j[12]), hips = yaw(j[23], j[24]);
      if (shoulders != null && hips != null) {
        rotation.add(wrap(shoulders - hips).abs());
      }
    }
  }

  Report report({double? weight, double? resistance}) {
    final scale = calibration.scale(height);
    return {
      'frames': frames,
      'lightMin': brightness.low,
      'lightMax': brightness.high,
      'gapMin': spacing.low,
      'gapMax': spacing.high,
      'height': height,
      'weight': weight,
      'resistance': resistance,
      'calibrated': calibration.ready,
      'scale': scale,
      'lean': lean.high,
      'rotation': rotation.high,
      'consistency': consistency(intervals),
      'intervals': intervals.length,
      'joints': {
        for (final e in joints.entries)
          if (e.value.angles.last != null)
            e.key: [
              e.value.angles.low,
              e.value.angles.high,
              e.value.angles.span,
              e.value.omega.low,
              e.value.omega.high,
              e.value.ik.span,
            ],
      },
      'difference': {for (final e in differences.entries) e.key: e.value.high},
      'paths': {
        for (final e in paths.entries)
          if (e.value.speed.high != null)
            e.key: [
              e.value.distance,
              e.value.speed.high,
              e.value.acceleration.high,
            ],
      },
      'turns': {for (final e in turns.entries) e.key: e.value.high},
      'trails': {
        for (final e in paths.entries)
          if (e.value.trail.length > 1)
            e.key: [
              for (final pt in e.value.trail)
                [(pt.x * 1000).round(), (pt.y * 1000).round()],
            ],
      },
    };
  }
}
