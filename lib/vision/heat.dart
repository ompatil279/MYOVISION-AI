part of 'loading.dart';

// Pose order: shoulder, elbow, wrist, hip, knee, ankle (left then right).
const heatJoints = [11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28];

String regionName(String name, Lift? lift) => switch (name) {
  'Rectus abdominis' when lift != Lift.plank => 'Abdominals',
  'Gluteus maximus' when lift == Lift.push => 'Glutes',
  'Adductor magnus' when lift == Lift.lunge => 'Adductors',
  _ => name,
};

class HeatFrame {
  HeatFrame(this.time, this.xyz, this.values, [this.cue]);
  final String? cue;
  final int time;
  final List<int?> xyz;
  // A single value is a shared estimate, never an inferred bilateral split.
  final Map<String, List<int>> values;
  factory HeatFrame.capture(Tracking p, int time, LoadSet? set, [String? cue]) {
    final xyz = <int?>[];
    for (final id in heatJoints) {
      final j = p.joints[id];
      for (final x in [j.wx, -j.wy, -j.wz]) {
        xyz.add(
          j.score >= .6 && x.isFinite && x.abs() < 3
              ? (x * 1000).round()
              : null,
        );
      }
    }
    return HeatFrame(time, xyz, set?.heat ?? const {}, cue);
  }
  // Three-point angle in model world coordinates. Feet are absent in clips.
  int? angle(Metric metric, int side) {
    if (metric == Metric.ankle || xyz.length != 36 || side < 0 || side > 1) {
      return null;
    }
    final (a, b, c) = switch (metric) {
      Metric.elbow => (0, 2, 4),
      Metric.knee => (6, 8, 10),
      Metric.shoulder => (6, 0, 2),
      _ => (0, 6, 8),
    };
    double dot = 0, u2 = 0, v2 = 0;
    for (int axis = 0; axis < 3; axis++) {
      int? at(int j) => xyz[(j + side) * 3 + axis];
      final x = at(a), y = at(b), z = at(c);
      if (x == null || y == null || z == null) return null;
      final u = (x - y).toDouble(), v = (z - y).toDouble();
      dot += u * v;
      u2 += u * u;
      v2 += v * v;
    }
    if (u2 < 2500 || v2 < 2500) return null;
    return (acos((dot / sqrt(u2 * v2)).clamp(-1, 1)) * 180 / pi).round();
  }

  List<Object> encode() => [time, xyz, values, ?cue];
  factory HeatFrame.read(List row) =>
      HeatFrame(row[0], List<int?>.from(row[1]), {
        for (final e in (row[2] as Map).entries)
          e.key as String: List<int>.from(e.value),
      }, row.length > 3 ? row[3] as String? : null);
}

class HeatTape {
  HeatTape({required this.retain});
  final bool retain;
  final clips = <int, List<HeatFrame>>{};
  final _buffer = Queue<HeatFrame>();
  HeatFrame? live;
  int? _sample;
  Lift? lift;
  int completed = 0, _size = 0;
  bool truncated = false;
  void gap() {
    live = null;
    _sample = null;
    _buffer.clear();
  }

  void add(Tracking p, int ms, LoadSet set, int reps, [String? cue]) {
    lift = set.lift;
    if (!p.visible || p.light < 48 || p.light > 222) {
      gap();
      return;
    }

    final frame = HeatFrame.capture(p, ms, set, retain ? cue : null);
    live = frame;
    if (!retain) return;
    if (cue == null &&
        _sample != null &&
        ms - _sample! < 80 &&
        reps == completed) {
      return;
    }
    _sample = ms;
    if (lift!.timed) {
      (clips[0] ??= []).add(frame);
      _size++;
    } else {
      _buffer.add(frame);
      while (_buffer.length > 240) {
        _buffer.removeFirst();
        truncated = true;
      }
      if (reps > completed) {
        if (_buffer.length >= 2) {
          clips[reps] = _buffer.toList();
          _size += _buffer.length;
        }
        completed = reps;
        _buffer.clear();
      }
    }
    // Bound the JSON column for Android SQLite cursor windows.
    while (_size > 900) {
      truncated = true;
      if (lift!.timed) {
        clips[0]!.removeAt(0);
        _size--;
      } else {
        _size -= clips.remove(clips.keys.first)!.length;
      }
    }
  }

  Report? report() => clips.isEmpty
      ? null
      : {
          'lift': lift!.name,
          'limited': truncated,
          'clips': {
            for (final e in clips.entries)
              e.key.toString(): [for (final f in e.value) f.encode()],
          },
        };
}
