import 'dart:collection';
import 'dart:math';

import 'biomechanics.dart';
import 'coach.dart';
import 'motion.dart';
import 'stability.dart';
import 'tracking.dart';

bool loweringFirst(Lift lift) => switch (lift) {
  Lift.squat ||
  Lift.lunge ||
  Lift.deadlift ||
  Lift.bench ||
  Lift.push ||
  Lift.extension => true,
  _ => false,
};

typedef _Point = ({int ms, double angle, double? stability, bool deviation});

// Estimate phase times from the primary angle. A sustained plateau is
// separated from travel time. Brief reversals stay in the surrounding phase.
Report? _measureCycle(Lift lift, List<_Point> points) {
  final angles = points.map((p) => p.angle).toList();
  final peak = angles.indexOf(angles.reduce(max));
  final span = angles[peak] - angles.first;
  if (peak < 2 ||
      peak > points.length - 3 ||
      span < (lift.target - lift.home).abs() * .35) {
    return null;
  }
  final held = List<bool>.filled(points.length, false);
  int start = 0;
  for (int i = 1; i < points.length; i++) {
    if ((angles[i] - angles[start]).abs() > 2.5) {
      start = i;
      continue;
    }
    if (points[i].ms - points[start].ms >= 300) {
      if (!held[i - 1]) {
        held.fillRange(start + 1, i + 1, true);
      } else {
        held[i] = true;
      }
    }
  }
  double outward = 0, inward = 0, hold = 0;
  for (int i = 1; i < points.length; i++) {
    final dt = (points[i].ms - points[i - 1].ms) / 1000;
    if (held[i]) {
      hold += dt;
    } else if (i <= peak) {
      outward += dt;
    } else {
      inward += dt;
    }
  }
  if (min(outward, inward) < .12) return null;
  final arc = span + angles[peak] - angles.last;
  return {
    'speed': arc / (outward + inward),
    'range': span,
    'con': loweringFirst(lift) ? inward : outward,
    'ecc': loweringFirst(lift) ? outward : inward,
    'hold': hold,
    ..._control(points),
  };
}

Report _control(List<_Point> p) {
  double valid = 0, score = 0, flagged = 0;
  for (int i = 1; i < p.length; i++) {
    final v = p[i], s = v.stability;
    if (s == null) continue;
    final dt = (v.ms - p[i - 1].ms) / 1000;
    valid += dt;
    score += dt * s;
    if (v.deviation) flagged += dt;
  }
  final enough = valid >= .3 && valid * 2000 >= p.last.ms - p.first.ms;
  return {
    'stability': enough ? score / valid : null,
    'flags': enough ? 100 * flagged / valid : null,
  };
}

class _Track {
  final rows = <Report>[];
  final buffer = <_Point>[], smooth = <_Point>[];
  _Point? anchor;
  int? last;
  int holdMs = 0;
  bool active = false;
  void gap() {
    last = null;
    anchor = null;
    buffer.clear();
    smooth.clear();
    active = false;
  }

  void add(Lift l, _Point raw) {
    if (last != null && (raw.ms <= last! || raw.ms - last! > 220)) gap();
    if (l.timed) {
      if (last != null) holdMs += raw.ms - last!;
      last = raw.ms;
      buffer.add(raw);
      if (raw.ms - buffer.first.ms >= 2000) {
        final angles = buffer.map((v) => v.angle).toList();
        rows.add({
          'hold': (raw.ms - buffer.first.ms) / 1000,
          'sway': angles.reduce(max) - angles.reduce(min),
          ..._control(buffer),
        });
        buffer
          ..clear()
          ..add(raw);
      }
      return;
    }
    if (smooth.isNotEmpty && (smooth.last.angle - raw.angle).abs() > 60) gap();
    last = raw.ms;
    smooth.add(raw);
    if (smooth.length < 3) return;
    final mid = smooth[1];
    final a = median(smooth.map((p) => p.angle).toList());
    smooth.removeAt(0);
    final v = (
      ms: mid.ms,
      angle: a,
      stability: mid.stability,
      deviation: mid.deviation,
    );
    final dist = (l.target - l.home).abs();
    if (!active) {
      if (a <= dist * .1) {
        if (anchor == null || a <= anchor!.angle || v.ms - anchor!.ms > 350) {
          anchor = v;
        }
        return;
      }
      if (anchor == null) return;
      buffer.add(anchor!);
      active = true;
    }
    buffer.add(v);
    final duration = v.ms - buffer.first.ms;
    if (duration > 12000) {
      gap();
      return;
    }
    if (a <= dist * .10 &&
        buffer.length >= 2 &&
        buffer[buffer.length - 2].angle <= dist * .10 &&
        (a <= buffer.first.angle + 1.5 ||
            a >= buffer[buffer.length - 2].angle - .25)) {
      if (a >= buffer[buffer.length - 2].angle && buffer.length > 2) {
        buffer.removeLast();
      }
      final r = duration >= 400 ? _measureCycle(l, buffer) : null;
      if (r != null) rows.add(r);
      buffer.clear();
      anchor = v;
      active = false;
    }
  }
}

double _cv(List<double> x) {
  final avg = x.reduce((a, b) => a + b) / x.length;
  return avg <= 0
      ? 0
      : 100 *
            sqrt(x.fold<double>(0, (s, v) => s + pow(v - avg, 2)) / x.length) /
            avg;
}

Report compareWindows(List<Report> rows, bool timed) {
  if (rows.length < 6) return {};
  final result = <String, dynamic>{};
  for (final key
      in timed
          ? ['sway', 'flags', 'stability']
          : [
              'speed',
              'range',
              'con',
              'ecc',
              'hold',
              'variability',
              'rangeCV',
              'flags',
              'stability',
            ]) {
    final pair = <double>[];
    for (final window in [rows.take(3), rows.skip(rows.length - 3)]) {
      final values = window
          .map(
            (e) =>
                e[key == 'variability'
                    ? 'speed'
                    : key == 'rangeCV'
                    ? 'range'
                    : key],
          )
          .whereType<num>()
          .map((v) => v.toDouble())
          .toList();
      if (values.length == 3) {
        pair.add(
          key == 'variability' || key == 'rangeCV'
              ? _cv(values)
              : median(values),
        );
      }
    }
    if (pair.length == 2) result[key] = pair;
  }
  return result;
}

class Performance {
  final _tracks = [_Track(), _Track()];
  final _pending = Queue<(Tracking, int)>();
  Lift? _lift;
  void gap() {
    _pending.clear();
    for (final t in _tracks) {
      t.gap();
    }
  }

  void add(
    Tracking frame,
    int ms,
    Lift? lift,
    StabilityEngine stability, {
    required double confidence,
    required Variation variation,
  }) {
    if (lift == null) {
      if (_lift != null) {
        gap();
        return;
      }
      _pending.add((frame, ms));
      while (_pending.length > 360 || ms - _pending.first.$2 > 12000) {
        _pending.removeFirst();
      }
      return;
    }
    if (!(confidence >= .78)) {
      gap();
      return;
    }
    if (lift != _lift) {
      for (final t in _tracks) {
        t.gap();
        t.rows.clear();
        t.holdMs = 0;
      }
      _lift = lift;
    }
    if (_pending.isNotEmpty) {
      final history = StabilityEngine();
      for (final (p, time) in _pending) {
        history.add(p, time, lift, 0);
        _sample(p, time, lift, history, variation);
      }
      _pending.clear();
    }
    _sample(frame, ms, lift, stability, variation);
  }

  void _sample(
    Tracking p,
    int ms,
    Lift l,
    StabilityEngine s,
    Variation variation,
  ) {
    for (int i = 0; i < 2; i++) {
      final t = _tracks[i], f = Features(p, i);
      if (!p.visible ||
          !(p.light >= 48 && p.light <= 222) ||
          !(f.quality(l) >= .8 && f.length >= .09) ||
          !f.matches(l, false, true)) {
        t.gap();
        continue;
      }
      final flags = s.signals.keys.any(
        (k) =>
            k == PatternFlag.sway ||
            k == PatternFlag.path ||
            k == PatternFlag.alignment ||
            k == PatternFlag.support ||
            (k == PatternFlag.difference && variation != Variation.alternating),
      );
      final value = l.timed
          ? f.hinge
          : (f.value(l) - l.home) * (l.target - l.home).sign;
      if (!value.isFinite) {
        t.gap();
        continue;
      }
      t.add(l, (
        ms: ms,
        angle: value,
        stability: s.workingSide == i ? s.score : null,
        deviation: flags,
      ));
    }
  }

  Report? report(Variation variation) {
    final l = _lift;
    if (l == null) return null;
    return {
      'timed': l.timed,
      'joint': l.timed ? 'Hip' : l.joint,
      'variation': variation.title,
      'sides': [
        for (int i = 0; i < 2; i++)
          if (_tracks[i].rows.isNotEmpty || _tracks[i].holdMs > 0)
            {
              'side': i == 0 ? 'Left' : 'Right',
              'seconds': _tracks[i].holdMs / 1000,
              'rows': _tracks[i].rows.toList(),
              'compare': compareWindows(_tracks[i].rows, l.timed),
            },
      ],
    };
  }
}
