import 'dart:math';

import 'biomechanics.dart';
import 'motion.dart';
import 'tracking.dart';
import 'stability.dart';

enum Variation {
  standard('Standard'),
  alternating('Alternating sides'),
  paused('Planned pauses'),
  partial('Partial range');

  const Variation(this.title);
  final String title;
}

typedef Cue = ({String title, String tip, Set<int> joints, String evidence});
typedef _Cycle = ({double span, double seconds});

// Measure excursions independently of the rep counter, so a return before
// the nominal target can still be compared with previous movement.
class _Travel {
  final reference = <_Cycle>[];
  final samples = <double>[];
  double? peak, home;
  int? started;
  int returned = 0;
  void clear() {
    samples.clear();
    started = null;
    peak = home = null;
    returned = 0;
  }

  _Cycle? get baseline => reference.length < 3
      ? null
      : (
          span: median(reference.map((r) => r.span).toList()),
          seconds: median(reference.map((r) => r.seconds).toList()),
        );
  _Cycle? update(Lift lift, double angle, int ms) {
    samples.add(angle);
    if (samples.length < 3) return null;
    if (samples.length > 3) samples.removeAt(0);
    final travel =
        (median(samples) - lift.home) * (lift.target - lift.home).sign;
    final distance = (lift.target - lift.home).abs();
    if (started == null) {
      if (travel <= distance * .10) {
        home = min(home ?? travel, travel);
        peak = 0;
      }
      if (peak != null && travel >= distance * .15) {
        started = ms;
        peak = travel;
      }
      return null;
    }
    final duration = (ms - started!) / 1000;
    if (duration > 12) {
      clear();
      return null;
    }
    peak = max(peak!, travel);
    returned = travel <= distance * .10 ? returned + 1 : 0;
    if (returned < 2) return null;
    final result = (span: peak! - home!, seconds: duration);
    home = travel;
    started = null;
    returned = 0;
    peak = 0;
    if (duration < .35 || result.span < distance * .35) return null;
    if (reference.length < 3) {
      if (result.span >= distance * .85) reference.add(result);
      return null;
    }
    return result;
  }
}

String pathTip(Lift lift) => switch (lift) {
  Lift.curl || Lift.hammer => 'Keep your upper arm steady as you curl.',
  Lift.bench => 'Return the weights along a consistent path.',
  Lift.row => 'Keep your torso still as you draw your elbows back.',
  Lift.legExtension => 'Keep your thighs resting on the seat.',
  Lift.legCurl => 'Keep your hips still while bending your knees.',
  Lift.calf => 'Raise and lower your heels without bouncing.',
  Lift.extension => 'Keep your elbows steady as you straighten your arms.',
  Lift.squat ||
  Lift.lunge => 'Try following the same knee path on the way back.',
  Lift.press => 'Guide your hands back along the same pressing path.',
  Lift.pull => 'Reduce the swing as you lower from the bar.',
  Lift.push => 'Move your shoulders and hips together.',
  Lift.lateral => 'Try raising your arms without shifting your torso.',
  Lift.deadlift => 'Keep the weight close as you hinge.',
  Lift.plank => 'Try keeping your hips steady over your support.',
};

class Coach {
  Coach([this.variation = Variation.standard]);
  bool quiet = false;
  final Variation variation;
  final _travel = [_Travel(), _Travel()];
  final _since = <PatternFlag, int>{};
  final _findings = <String, Report>{};
  Lift? _lift;
  Cue? current;
  int? _last, _sinceClear;
  int _until = 0, _next = 0, _usable = 0;
  bool reliable = false;
  PatternFlag? recovery;
  int? clearSince;
  void gap() {
    recovery = null;
    clearSince = null;
    _since.clear();
    for (final t in _travel) {
      t.clear();
    }
    current = null;
    reliable = false;
    _last = _sinceClear = null;
  }

  // Return only a fresh cue for speech, keeping display state separate.
  Cue? add(
    Tracking p,
    int ms,
    Lift? lift,
    StabilityEngine stability, {
    required double recognition,
  }) {
    if (lift != _lift) {
      gap();
      for (final t in _travel) {
        t.reference.clear();
      }
      _findings.clear();
      _lift = lift;
      _usable = _next = 0;
    }
    if (_last != null && (ms <= _last! || ms - _last! > 220)) gap();
    final side = stability.workingSide;
    if (lift == null ||
        side == null ||
        !(recognition >= .78) ||
        !p.visible ||
        !(p.light >= 48 && p.light <= 222)) {
      gap();
      return null;
    }
    final sides = [Features(p, 0), Features(p, 1)];
    bool valid(int i) {
      final f = sides[i];
      if (!(f.quality(lift) >= .80 && f.length >= .09)) return false;
      if (lift == Lift.plank || lift == Lift.push) {
        return f.vertical.abs() < .55 &&
            f.knee > 130 &&
            f.hinge > 120 &&
            f.elbow.y > f.shoulder.y;
      }
      return f.matches(lift, false, true);
    }

    if (!valid(side)) {
      gap();
      return null;
    }
    _last = ms;
    _sinceClear ??= ms;
    reliable = true;
    _usable++;
    bool clearJoints(Set<int> ids) =>
        ids.every((j) => p.joints[j].score >= .8 && valid(j.isEven ? 1 : 0));
    if (ms >= _until || (current != null && !clearJoints(current!.joints))) {
      current = null;
    }
    Cue? candidate;
    PatternFlag? issue;
    final joint = switch (lift.metric) {
      Metric.ankle => 27,
      Metric.elbow => 13,
      Metric.knee => 25,
      Metric.shoulder => 11,
      _ => 23,
    };
    for (int i = 0; i < 2 && !lift.timed; i++) {
      final tracker = _travel[i];
      if (!valid(i)) {
        tracker.clear();
        continue;
      }
      final cycle = tracker.update(lift, sides[i].value(lift), ms);
      final base = tracker.baseline;
      if (cycle == null || base == null) continue;
      final label = i == 0 ? 'Left' : 'Right';
      if (variation != Variation.partial &&
          cycle.span < base.span * .76 &&
          base.span - cycle.span > 12) {
        candidate = (
          title: 'Shorter range',
          tip:
              'If comfortable, match your earlier ${lift.joint.toLowerCase()} range.',
          joints: {joint + i},
          evidence:
              '$label · ${cycle.span.round()}° from start vs ${base.span.round()}° earlier',
        );
      } else if (variation != Variation.paused &&
          (cycle.seconds - base.seconds).abs() > max(.35, base.seconds * .32)) {
        candidate ??= (
          title: 'Changing tempo',
          tip: 'Try returning to your earlier rhythm.',
          joints: {joint + i},
          evidence:
              '$label · ${cycle.seconds.toStringAsFixed(1)} s vs ${base.seconds.toStringAsFixed(1)} s earlier',
        );
      }
    }
    for (final kind in [
      PatternFlag.difference,
      PatternFlag.alignment,
      PatternFlag.path,
      PatternFlag.sway,
      PatternFlag.support,
    ]) {
      final ids = stability.signals[kind];
      if (ms - _sinceClear! < 850 ||
          ids == null ||
          !clearJoints(ids) ||
          (kind == PatternFlag.difference &&
              variation == Variation.alternating)) {
        _since.remove(kind);
        continue;
      }
      final start = _since.putIfAbsent(kind, () => ms);
      if (ms - start < 320) continue;
      final floor = lift == Lift.push || lift == Lift.plank;
      final elbow = lift.pattern == Pattern.curl || lift == Lift.extension;
      final (title, tip) = switch (kind) {
        PatternFlag.difference => (
          'Uneven movement',
          'Try moving both sides together.',
        ),
        PatternFlag.alignment when floor => (
          'Hip alignment',
          'Try keeping your hips in line with your shoulders and knees.',
        ),
        PatternFlag.sway || PatternFlag.alignment => (
          'Torso movement',
          'Steady your torso through the next movement.',
        ),
        PatternFlag.support => (
          'Hip drift',
          floor
              ? 'Keep your hips steady as you brace.'
              : 'Try keeping your hips centred.',
        ),
        _ => (elbow ? 'Elbow drift' : 'Path change', pathTip(lift)),
      };
      if (candidate == null) issue = kind;
      candidate ??= (
        title: title,
        tip: tip,
        joints: ids,
        evidence: kind == PatternFlag.difference
            ? 'Both sides · ${lift.joint.toLowerCase()} angles differ'
            : '${side == 0 ? "Left" : "Right"} side · repeated across frames',
      );
    }
    if (candidate == null) {
      if (quiet ||
          recovery == null ||
          !stability.assessed.contains(recovery) ||
          stability.score == null ||
          stability.signals.isNotEmpty ||
          stability.score! < 85) {
        clearSince = null;
        return null;
      }
      clearSince ??= ms;
      if (ms < _next || ms - clearSince! < 1600) return null;
      recovery = null;
      clearSince = null;
      _until = ms + 1800;
      _next = ms + 2000;
      return current = (
        title: 'Steadier movement',
        tip: 'Better control. Keep that rhythm.',
        joints: <int>{},
        evidence: 'Stable tracking after correction',
      );
    }
    clearSince = null;
    final cue = candidate;
    final item = _findings.putIfAbsent(
      cue.title,
      () => <String, dynamic>{
        'title': cue.title,
        'tip': cue.tip,
        'count': 0,
        'last': -10000,
      },
    );
    if (ms - item['last'] >= 4000) {
      item['count']++;
      item['evidence'] = cue.evidence;
    }
    item['last'] = ms;
    if (ms < _next) return null;
    recovery = issue;
    current = cue;
    _until = ms + 3500;
    _next = ms + (quiet ? 12000 : 6500);
    return cue;
  }

  Report report() {
    final rows =
        _findings.values.map((v) => Report.of(v)..remove('last')).toList()
          ..sort((a, b) => (b['count'] as int).compareTo(a['count']));
    return {
      'variation': variation.title,
      'usable': _usable,
      'rows': rows,
      'baseline': [
        for (int i = 0; i < 2; i++)
          if (_travel[i].baseline case final b?)
            '${i == 0 ? "Left" : "Right"} · ${b.span.round()}° from start · ${b.seconds.toStringAsFixed(1)} s',
      ],
    };
  }
}
