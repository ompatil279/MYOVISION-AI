import 'dart:math';

import 'biomechanics.dart';
import 'motion.dart';
import 'tracking.dart';

// Experimental dead bands, expressed in torso lengths and degrees.
// Exclude exercises which allow alternating arms or split stance from symmetry.
typedef Profile = ({double lane, double tilt, bool paired});
Profile profile(Lift l) => switch (l) {
  Lift.curl || Lift.hammer => (lane: .10, tilt: 10, paired: false),
  Lift.bench || Lift.row => (lane: .18, tilt: 12, paired: true),
  Lift.legExtension || Lift.legCurl => (lane: .13, tilt: 10, paired: false),
  Lift.calf => (lane: .10, tilt: 9, paired: true),
  Lift.extension => (lane: .13, tilt: 12, paired: false),
  Lift.squat => (lane: .16, tilt: 12, paired: true),
  Lift.lunge => (lane: .22, tilt: 16, paired: false),
  Lift.deadlift => (lane: .22, tilt: 14, paired: true),
  Lift.press => (lane: .24, tilt: 12, paired: true),
  Lift.pull => (lane: .14, tilt: 14, paired: true),
  Lift.lateral => (lane: .12, tilt: 10, paired: true),
  Lift.push => (lane: .20, tilt: 14, paired: false),
  Lift.plank => (lane: .08, tilt: 9, paired: false),
};

typedef _Frame = ({
  int ms,
  double angle,
  double lane,
  double lean,
  double? support,
  double? asym,
  bool frontal,
});

enum PatternFlag {
  oscillation,
  speed,
  path,
  sway,
  alignment,
  support,
  difference,
  tempo,
}

typedef _Part = ({
  PatternFlag kind,
  String label,
  double severity,
  int weight,
  Set<int> ids,
});

double _range(List<double> x) => x.reduce(max) - x.reduce(min);
double _span(List<double> x) {
  final sorted = x.toList()..sort();
  return sorted[sorted.length - 2] - sorted[1];
}

class StabilityEngine {
  Lift? _lift;
  int? _side, _lastRep;
  int _reps = 0, _duration = 0;
  final _frames = <_Frame>[];
  final _intervals = <double>[];
  final _loss = <String, double>{}, _available = <String, double>{};
  Set<int> flagged = const {};
  final assessed = <PatternFlag>{};
  final signals = <PatternFlag, Set<int>>{};
  int? get workingSide => _side;
  double? score;
  String status = 'Waiting for movement';

  void gap([String reason = 'Gathering frames']) {
    _frames.clear();
    _side = null;
    _lastRep = null;
    _intervals.clear();
    assessed.clear();
    signals.clear();
    flagged = const {};
    score = null;
    status = reason;
  }

  void add(Tracking p, int ms, Lift? lift, int reps) {
    if (lift != _lift) {
      gap();
      _duration = 0;
      _loss.clear();
      _available.clear();
      _lift = lift;
    }
    if (lift == null) return gap('Choose or identify exercise');
    if (!p.visible || !p.light.isFinite || p.light < 48 || p.light > 222) {
      return gap('Check light and visibility');
    }
    if (_frames.isNotEmpty) {
      final dt = ms - _frames.last.ms;
      if (dt <= 0 || dt > 180) gap('Tracking interrupted');
    }
    final left = Features(p, 0), right = Features(p, 1);
    final side = _side ?? (left.quality(lift) >= right.quality(lift) ? 0 : 1);
    final f = side == 0 ? left : right, other = side == 0 ? right : left;
    if (!(f.quality(lift) >= .72 && f.length >= .09)) {
      return gap('Show the full moving side');
    }
    final spec = profile(lift);
    final floor = lift == Lift.plank || lift == Lift.push;
    final legs = lift.pattern == Pattern.legs || lift == Lift.deadlift;
    if (floor
        ? f.vertical.abs() > .62 || f.hinge < 115 || f.knee < 120
        : (!legs && !f.matches(lift, false, true)) ||
              (legs && f.vertical < -.1)) {
      return gap('Check exercise and view');
    }
    _side = side;
    final frontal =
        other.shoulder.score >= .72 &&
        other.hip.score >= .72 &&
        (other.shoulder.x - f.shoulder.x).abs() > .50 * f.length &&
        (other.hip.x - f.hip.x).abs() > .28 * f.length;
    final anchor = lift == Lift.pull || floor ? 15 : 27;
    final laneId = switch (lift) {
      Lift.curl || Lift.hammer || Lift.extension => 13,
      Lift.squat || Lift.lunge => 25,
      Lift.deadlift || Lift.press => 15,
      Lift.lateral || Lift.pull || Lift.push => 11,
      Lift.plank => 23,
      Lift.bench || Lift.row => 15,
      Lift.legExtension || Lift.legCurl => 25,
      Lift.calf => 29,
    };
    final origin = switch (lift) {
      Lift.squat || Lift.lunge || Lift.deadlift => 27,
      Lift.lateral || Lift.pull => 23,
      Lift.push || Lift.plank => 15,
      Lift.legExtension || Lift.legCurl => 23,
      Lift.calf => 31,
      _ => 11,
    };
    final lean = floor
        ? 180 - f.hinge
        : atan2(f.shoulder.x - f.hip.x, f.hip.y - f.shoulder.y) * 180 / pi;
    final frame = (
      ms: ms,
      angle: f.value(lift),
      lane: (f.j(laneId).x - f.j(origin).x) / f.length,
      lean: lean,
      support:
          f.j(anchor).score >= .72 && (floor || frontal || lift == Lift.pull)
          ? (f.hip.x - f.j(anchor).x) / f.length
          : null,
      asym: spec.paired && frontal && other.quality(lift) >= .72
          ? (f.value(lift) - other.value(lift)).abs()
          : null,
      frontal: frontal,
    );
    if (![
      frame.angle,
      frame.lane,
      frame.lean,
      frame.support ?? 0,
      frame.asym ?? 0,
    ].every((v) => v.isFinite)) {
      return gap('Unclear landmarks');
    }
    if (_frames.isNotEmpty && (frame.angle - _frames.last.angle).abs() > 60) {
      return gap('Tracking jump');
    }
    if (_frames.isNotEmpty && reps == _reps + 1 && !lift.timed) {
      if (_lastRep != null) {
        _intervals.add((ms - _lastRep!).toDouble());
        if (_intervals.length > 6) _intervals.removeAt(0);
      }
      _lastRep = ms;
    }
    _reps = reps;
    if (_frames.isNotEmpty && ms - _frames.last.ms < 75) return;
    _frames.add(frame);
    _frames.removeWhere((v) => ms - v.ms > 1250);
    if (_frames.length < 9 || ms - _frames.first.ms < 850) return;
    final angles = <double>[], speeds = <double>[];
    for (int i = 1; i < _frames.length - 1; i++) {
      angles.add(
        median([_frames[i - 1].angle, _frames[i].angle, _frames[i + 1].angle]),
      );
      if (i > 1) {
        speeds.add(
          (angles.last - angles[angles.length - 2]) *
              1000 /
              (_frames[i].ms - _frames[i - 1].ms),
        );
      }
    }
    if (!lift.timed && _range(angles) < 10) {
      score = null;
      assessed.clear();
      signals.clear();
      flagged = const {};
      status = 'Waiting for movement';
      return;
    }
    // Hysteresis counts only sustained excursions beyond the angular dead band.
    var direction = 0, turns = 0;
    double extreme = angles.first;
    for (final a in angles) {
      final d = a - extreme;
      if (direction * d > 0) {
        extreme = a;
        continue;
      }
      if (d.abs() < 6) continue;
      if (direction != 0) turns++;
      direction = d.sign.toInt();
      extreme = a;
    }
    final changes = [
      for (int i = 1; i < speeds.length; i++) (speeds[i] - speeds[i - 1]).abs(),
    ]..sort();
    final parts = <_Part>[];
    final joint = switch (lift.metric) {
      Metric.ankle => 27,
      Metric.elbow => 13,
      Metric.shoulder => 11,
      Metric.knee => 25,
      _ => 23,
    };
    final name = lift.timed ? 'Hip' : lift.joint;
    final prefix = side == 0 ? 'Left' : 'Right';
    void part(
      PatternFlag kind,
      String label,
      num value,
      num dead,
      num width,
      int weight,
      Set<int> ids,
    ) {
      parts.add((
        kind: kind,
        label: label,
        severity: ((value - dead) / width).clamp(0.0, 1.0),
        weight: weight,
        ids: ids,
      ));
    }

    part(
      PatternFlag.oscillation,
      '$prefix $name · oscillation',
      turns,
      lift.timed ? 0 : 2,
      3,
      18,
      {joint + side},
    );
    part(
      PatternFlag.speed,
      '$prefix $name · speed changes',
      changes[(changes.length * .75).floor()],
      lift.timed ? 28 : 65,
      110,
      15,
      {joint + side},
    );
    final front = _frames.every((v) => v.frontal);
    // A rowing arc includes intentional horizontal travel.
    if (lift != Lift.row && (!legs || lift == Lift.deadlift || front)) {
      final segment = const {
        11: 'shoulder',
        13: 'elbow',
        15: 'wrist',
        23: 'hip',
        25: 'knee',
        29: 'heel',
      }[laneId];
      part(
        PatternFlag.path,
        '$prefix $segment · path drift',
        _span(_frames.map((v) => v.lane).toList()),
        spec.lane,
        .35,
        20,
        {laneId + side},
      );
    } else if (legs) {
      // Side-on knees intentionally advance. Estimate departures from the
      // local trajectory rather than penalising total horizontal travel.
      final residuals = <double>[];
      for (int i = 2; i < _frames.length - 2; i++) {
        final a = _frames[i - 2], b = _frames[i], c = _frames[i + 2];
        final expected =
            a.lane + (c.lane - a.lane) * (b.ms - a.ms) / (c.ms - a.ms);
        residuals.add((expected - b.lane).abs());
      }
      part(
        PatternFlag.path,
        '$prefix knee · uneven path',
        median(residuals),
        spec.lane / 2,
        .20,
        20,
        {25 + side},
      );
    }
    final leanSeries = _frames.map((v) => v.lean).toList();
    if (!legs || front) {
      part(
        PatternFlag.sway,
        '$prefix torso · sway',
        _span(leanSeries),
        spec.tilt,
        22,
        14,
        {11 + side, 23 + side},
      );
      if (lift != Lift.bench && lift != Lift.row && lift != Lift.legCurl) {
        part(
          PatternFlag.alignment,
          floor
              ? '$prefix hip · possible bend'
              : '$prefix trunk · possible lean',
          median(leanSeries.map((v) => v.abs()).toList()),
          spec.tilt,
          25,
          18,
          {11 + side, 23 + side},
        );
      }
    }
    if (_frames.every((v) => v.support != null)) {
      part(
        PatternFlag.support,
        '$prefix hip · drift relative to ${anchor == 15 ? "hand" : "foot"}',
        _span(_frames.map((v) => v.support!).toList()),
        spec.lane + .06,
        .42,
        12,
        {23 + side, anchor + side},
      );
    }
    if (_frames.every((v) => v.asym != null)) {
      part(
        PatternFlag.difference,
        'Both $name angles · difference',
        median(_frames.map((v) => v.asym!).toList()),
        15,
        30,
        16,
        {joint, joint + 1},
      );
    }
    final repeat = consistency(_intervals);
    if (repeat != null) {
      part(
        PatternFlag.tempo,
        'Whole rep · timing variation',
        100 - repeat,
        10,
        25,
        10,
        {},
      );
    }
    if (parts.length < 3) {
      score = null;
      assessed.clear();
      signals.clear();
      flagged = const {};
      status = 'Need another view or more reps';
      return;
    }
    final dt = ms - _frames[_frames.length - 2].ms;
    final total = parts.fold<int>(0, (s, p) => s + p.weight);
    _duration += dt;
    double penalty = 0, largest = 0;
    assessed.clear();
    signals.clear();
    final alerts = <int>{};
    status = 'No persistent deviation';
    for (final item in parts) {
      assessed.add(item.kind);
      final budget = 100 * item.weight / total;
      final loss = budget * item.severity;
      penalty += loss;
      _loss[item.label] = (_loss[item.label] ?? 0) + dt * loss;
      _available[item.label] = (_available[item.label] ?? 0) + dt * budget;
      if (item.severity >= .3) {
        signals[item.kind] = item.ids;
        alerts.addAll(item.ids);
        if (loss > largest) {
          largest = loss;
          status = item.label;
        }
      }
    }
    flagged = alerts;
    score = (100 - penalty).clamp(0.0, 100.0);
  }

  Report report() => {
    'version': 1,
    'exercise': _lift?.name,
    'ms': _duration,
    'score': _duration == 0
        ? null
        : (100 - _loss.values.fold<double>(0, (a, b) => a + b) / _duration)
              .clamp(0.0, 100.0),
    'parts': [
      for (final key in _loss.keys)
        {
          'label': key,
          'lost': _loss[key]! / _duration,
          'weight': _available[key]! / _duration,
        },
    ],
  };
}
