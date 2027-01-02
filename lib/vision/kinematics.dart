import 'dart:math';

import 'tracking.dart';
import 'motion.dart';
import 'coach.dart';

enum AxisJoint {
  shoulder([23, 11, 13]),
  elbow([11, 13, 15]),
  hip([11, 23, 25]),
  knee([23, 25, 27]),
  ankle([25, 27, 31]),
  torso([11, 23]);

  const AxisJoint(this.ids);
  final List<int> ids;
  String get title => name[0].toUpperCase() + name.substring(1);
  int get center => ids[1];
  double? measure(Tracking p, int side) {
    if (p.joints.length != 33 || p.lighting != 'Light OK') return null;
    final v = <Joint>[];
    for (final id in ids) {
      final j = p.joints[id + side];
      if (!valid(j)) return null;
      v.add(j);
    }
    if (this == torso) {
      final x = v[0].x - v[1].x, y = v[1].y - v[0].y;
      return x * x + y * y < .003 ? null : atan2(x.abs(), y) * 180 / pi;
    }
    final a = bend(v.first, v[1], v.last);
    return a.isFinite ? a : null;
  }

  static bool valid(Joint j) =>
      j.score >= .8 &&
      j.score <= 1 &&
      j.x >= 0 &&
      j.x <= 1 &&
      j.y >= 0 &&
      j.y <= 1;
}

const poseIds = [11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28, 31, 32];

class ObservationFrame {
  ObservationFrame(this.ms, this.phase, this.xy, this.angles);
  final int ms;
  final String phase;
  final List<int?> xy, angles;
  int? angle(AxisJoint axis, int side) => angles[axis.index * 2 + side];
  Point<int>? point(int id) {
    final i = poseIds.indexOf(id) * 2;
    if (i < 0 || xy[i] == null || xy[i + 1] == null) return null;
    return Point(xy[i]!, xy[i + 1]!);
  }

  List encode() => [ms, phase, xy, angles];
  static ObservationFrame? read(Object? value) {
    if (value case [int t, String phase, List xy, List angles]) {
      bool ok(List v, int length, int max) =>
          v.length == length &&
          v.every((n) => n == null || n is int && n >= 0 && n <= max);
      if (t >= 0 && ok(xy, 28, 1000) && ok(angles, 12, 180)) {
        return ObservationFrame(t, phase, xy.cast<int?>(), angles.cast<int?>());
      }
    }
    return null;
  }
}

class PoseLog {
  final frames = <ObservationFrame>[];
  final cues = <Map<String, dynamic>>[];
  bool limited = false;
  Lift? _lift;
  void add(
    Tracking p,
    int ms,
    Lift? lift,
    String phase,
    bool consent,
    Cue? cue,
    bool reliable,
  ) {
    if (lift == null) return;
    if (_lift != lift) {
      frames.clear();
      cues.clear();
      limited = false;
      _lift = lift;
    }
    if (cue != null && cues.length < 120) {
      cues.add({
        'ms': ms,
        'title': cue.title,
        'tip': cue.tip,
        'evidence': cue.evidence,
        'ids': cue.joints.toList(),
        'reliable': reliable,
      });
    }
    if (!consent || !p.visible || p.lighting != 'Light OK') return;
    if (frames.length >= 900) {
      limited = true;
      return;
    }
    if (frames.isNotEmpty &&
        (ms <= frames.last.ms || cue == null && ms - frames.last.ms < 100)) {
      return;
    }
    final xy = <int?>[];
    for (final id in poseIds) {
      final j = p.joints[id];
      if (AxisJoint.valid(j)) {
        xy.add((j.x * 1000).round());
        xy.add((j.y * 1000).round());
      } else {
        xy.add(null);
        xy.add(null);
      }
    }
    frames.add(
      ObservationFrame(ms, phase, xy, [
        for (final a in AxisJoint.values)
          for (int s = 0; s < 2; s++) a.measure(p, s)?.round(),
      ]),
    );
  }

  Map? report(Lift? lift) => _lift != lift || (frames.isEmpty && cues.isEmpty)
      ? null
      : {
          'v': 1,
          'frames': [for (final f in frames) f.encode()],
          'cues': cues,
          'limited': limited,
        };
}

class Signal {
  Signal(Map? report) {
    final log = report?['signals'];
    if (log is! Map || log['v'] != 1) return;
    limited = log['limited'] == true;
    if (log['frames'] case final List rows) {
      for (final row in rows.take(900)) {
        final f = ObservationFrame.read(row);
        if (f != null && (frames.isEmpty || frames.last.ms < f.ms)) {
          frames.add(f);
        }
      }
    }
    if (log['cues'] case final List rows) {
      cues.addAll(
        rows
            .whereType<Map>()
            .where(
              (m) => m['ms'] is int && m['ids'] is List && m['title'] is String,
            )
            .take(120),
      );
    }
  }
  final frames = <ObservationFrame>[];
  final cues = <Map>[];
  bool limited = false;
  int _lowerBound(int t) {
    int a = 0, b = frames.length;
    while (a < b) {
      final mid = (a + b) ~/ 2;
      if (frames[mid].ms < t) {
        a = mid + 1;
      } else {
        b = mid;
      }
    }
    return a;
  }

  ObservationFrame? near(int t) {
    int a = _lowerBound(t);
    if (a > 0 &&
        (a == frames.length || t - frames[a - 1].ms < frames[a].ms - t)) {
      a--;
    }
    return a < frames.length && (frames[a].ms - t).abs() <= 150
        ? frames[a]
        : null;
  }

  List<ObservationFrame> window(int start, int end) {
    if (start > end || frames.isEmpty) return const [];
    final first = _lowerBound(start);
    final last = end >= frames.last.ms ? frames.length : _lowerBound(end + 1);
    return frames.sublist(first, last);
  }
}

/// Peak absolute displacement from the first sample, in elapsed milliseconds.
int? peakTime(List<ObservationFrame> rows, AxisJoint axis, int side) {
  if (rows.length < 4) return null;
  int? time;
  int largest = 4, previous = rows.first.ms;
  final base = rows.first.angle(axis, side);
  if (base == null) return null;
  for (final r in rows) {
    final v = r.angle(axis, side);
    if (v == null || r.ms - previous > 300) return null;
    previous = r.ms;
    if ((v - base).abs() > largest) {
      time = r.ms;
      largest = (v - base).abs();
    }
  }
  return time;
}
