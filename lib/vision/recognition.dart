import 'dart:math';

import 'motion.dart';
import 'performance.dart' show loweringFirst;
import 'tracking.dart';

class RestTimer {
  int seconds = 60;
  int? end;
  int span = 60;
  bool _announced = false;
  bool _previewed = false;
  // Consume even in the background. Never queue speech after the window.
  bool takePreview(int now) {
    if (end == null || _previewed || remaining(now) > 10) return false;
    _previewed = true;
    return span >= 15 && remaining(now) >= 8;
  }

  int? interval;
  void start(int now, {int? overrideSeconds}) {
    interval = overrideSeconds ?? seconds;
    span = interval!;
    end = now + span * 1000;
    _announced = false;
    _previewed = false;
  }

  // Only change this interval. Preserve fractional seconds and the preset.
  void adjust(int now, int delta) {
    if (end == null) return;
    final prior = max(now, end!);
    final updated = max(now, prior + delta * 1000);
    span = end! <= now ? max(1, delta) : max(1, span + delta);
    end = updated;
    if (updated > now) _announced = false;
  }

  bool takeAlert(int now) {
    if (end == null || now < end! || _announced) return false;
    _announced = true;
    return true;
  }

  int remaining(int now) => max(0, ((end ?? now) - now) / 1000).ceil();
  void skip() => end = null;
}

// Each side must independently complete a cycle. Never splice two limbs.
class Cycle {
  Cycle(this.lift);
  final Lift lift;
  int stage = 0, stable = 0, started = 0, last = -1, gripVotes = 0, votes = 0;
  double? low, high;
  bool tracked = false, partial = false;
  int? turn;
  double minQuality = 1;
  final samples = <List<int>>[];
  void origin(int ms, double value) {
    started = ms;
    samples
      ..clear()
      ..add([0, value.round()]);
  }

  Map<String, dynamic>? completed;
  void finish(int ms, bool full) {
    final ready = tracked && low != null && high != null;
    final split = turn;
    final phased = ready && split != null && split > started && split < ms;
    final downFirst = loweringFirst(lift);
    completed = {
      'full': full,
      'start': started,
      'end': ms,
      'ms': ms - started,
      'tracked': ready,
      'quality': minQuality,
      if (ready && ms - started <= 12000)
        'trace': [
          ...samples,
          if (samples.isNotEmpty && samples.last.first < ms - started)
            [ms - started, degrees!.round()],
        ],
      if (ready) ...{'min': low, 'max': high, 'range': high! - low!},
      if (phased) ...{
        'eccMs': downFirst ? split - started : ms - split,
        'conMs': downFirst ? ms - split : split - started,
      },
    };
  }

  int excursion = 0, returnFrames = 0;
  double toe = 0;

  Map<String, double>? detail;
  double? degrees;
  double wrist = 0, shoulder = 0, scale = 1, score = 0;
  String phase = 'Get ready';
  void reset() {
    excursion = returnFrames = 0;
    partial = false;
    stage = stable = gripVotes = votes = 0;
    last = -1;
    degrees = null;
    tracked = false;
    detail = null;
    turn = null;
    completed = null;
    phase = 'Get ready';
  }

  bool step(Features f, int ms, bool manual) {
    partial = false;
    completed = null;
    final q = f.quality(lift);
    if (last >= 0 && (ms - last > 550 || ms <= last)) reset();
    if (!(q >= .45) || !f.matches(lift, false, manual)) {
      reset();
      phase = 'Adjust position';
      return false;
    }
    final prior = last;
    last = ms;
    final angle = f.value(lift);
    degrees = angle;
    final progress = (angle - lift.home) / (lift.target - lift.home);
    final home = progress <= 0, peak = progress >= 1;
    if (stage > 0) {
      minQuality = min(minQuality, q);
      if (samples.isNotEmpty &&
          ms - started - samples.last.first >= 80 &&
          samples.length < 151) {
        samples.add([ms - started, angle.round()]);
      }
      if ((lift.target > lift.home && angle > (high ?? angle)) ||
          (lift.target < lift.home && angle < (low ?? angle))) {
        turn = ms;
      }
    }
    if (stage == 1) {
      if (q < .8 || ms - prior > 220 || f.p.light < 48 || f.p.light > 222) {
        tracked = false;
      }
      if (progress >= .35 && !peak) {
        excursion++;
        returnFrames = 0;
      }
      if (peak) excursion = 0;
      if (!home) returnFrames = 0;
      if (home && excursion >= 2) {
        if (++returnFrames < 2) return false;
        partial = ms - started >= 300 && ms - started <= 12000 && tracked;
        if (partial) finish(ms, false);
        excursion = returnFrames = 0;
      } else if (home) {
        excursion = 0;
      }
    }
    if (stage == 1 && home) {
      toe = f.j(31).y;
      wrist = f.wrist.y;
      shoulder = f.shoulder.y;
      scale = f.length;
      origin(ms, angle);
      gripVotes = votes = 0;
      score = q;
    }
    if (stage == 0 || (stage == 1 && home)) {
      turn = null;
      minQuality = q;
      low = high = angle;
      tracked = q >= .8 && f.p.light >= 48 && f.p.light <= 222;
    } else {
      if (q < .8 || f.p.light < 48 || f.p.light > 222 || ms - prior > 220) {
        tracked = false;
      }
      low = min(low ?? angle, angle);
      high = max(high ?? angle, angle);
    }
    if (stage != 0 && ms - started > 12000) {
      reset();
      return false;
    }
    if (stage == 1 &&
        lift.pattern == Pattern.curl &&
        progress > .2 &&
        f.grip != null) {
      votes++;
      if (f.grip == lift) gripVotes++;
    }
    phase = switch (stage) {
      0 => 'Find start position',
      1 => home ? 'Ready' : lift.outward,
      _ => peak ? 'At target' : lift.inward,
    };
    if (!(stage == 1 ? peak : home)) {
      stable = 0;
      return false;
    }
    if (++stable < 2) return false;
    stable = 0;
    if (stage == 0) {
      stage = 1;
      origin(ms, angle);
      score = q;
      toe = f.j(31).y;
      wrist = f.wrist.y;
      shoulder = f.shoulder.y;
      scale = f.length;
      phase = 'Ready';
      return false;
    }
    if (stage == 1) {
      if (ms - started < 100 || !f.matches(lift, true, manual)) return false;
      final handTravel = (wrist - f.wrist.y) / scale,
          bodyTravel = (shoulder - f.shoulder.y) / scale;
      if (!manual) {
        if (lift == Lift.bench &&
            (handTravel > -.20 || bodyTravel.abs() > .25)) {
          return false;
        }
        if (lift == Lift.row && (handTravel < .22 || bodyTravel.abs() > .28)) {
          return false;
        }
        if (lift == Lift.calf &&
            ((toe - f.j(31).y).abs() > .10 * scale || bodyTravel < .045)) {
          return false;
        }
        if (lift == Lift.extension &&
            (bodyTravel.abs() > .22 || handTravel > -.23)) {
          return false;
        }
        if (lift == Lift.press &&
            (handTravel < .42 || bodyTravel.abs() > .32)) {
          return false;
        }
        if (lift == Lift.pull && (bodyTravel < .24 || handTravel.abs() > .32)) {
          return false;
        }
        if (lift == Lift.push && bodyTravel > -.10) return false;
        if (lift.pattern == Pattern.legs && bodyTravel > -.12) return false;
      }
      score = (score + q) / 2;
      stage = 2;
      phase = 'At target';
      return false;
    }
    final valid = ms - started >= 300;
    if (valid) finish(ms, true);
    turn = null;
    minQuality = q;
    final seconds = (ms - started) / 1000;
    detail = valid && tracked && high != null && low != null
        ? {
            'duration': seconds,
            'range': high! - low!,
            'speed': 2 * (high! - low!) / seconds,
          }
        : null;
    low = high = angle;
    tracked = q >= .8;
    score = (score + q) / 2;
    stage = 1;
    phase = 'Ready';
    origin(ms, angle);
    toe = f.j(31).y;
    wrist = f.wrist.y;
    shoulder = f.shoulder.y;
    scale = f.length;
    return valid;
  }
}

class ExerciseEngine {
  ExerciseEngine([this.manual]);
  Lift? manual, detected, suggestion;
  Lift? get selected => manual ?? detected;
  final cycles = {
    for (final l in Lift.values)
      if (!l.timed) l: [Cycle(l), Cycle(l)],
  };
  final events = <Lift, List<Map<String, dynamic>>>{};
  final _tips = <(Lift, int, String)>[];
  void noteCue(int ms, String? text) {
    final l = selected;
    if (l != null && text != null) _tips.add((l, ms, text));
  }

  List<Map<String, dynamic>> timeline(String variation) {
    final l = selected;
    return [
      for (final row in events[l] ?? const <Map<String, dynamic>>[])
        {
          ...row,
          'variation': variation,
          'cues': [
            for (final (lift, ms, text) in _tips)
              if (lift == l && ms > row['start'] && ms <= row['end']) text,
          ],
        },
    ];
  }

  void record(Lift lift, Cycle cycle, int side, int? rep) {
    final measured = cycle.completed;
    if (measured == null) return;
    (events[lift] ??= []).add({...measured, 'rep': rep, 'side': side});
  }

  final details = <Lift, Map<String, Map<String, double>>>{};
  final counts = <Lift, int>{}, lastRep = <Lift, int>{};
  final partials = <Lift, int>{}, lastPartial = <Lift, int>{};
  int get incomplete => partials[selected] ?? 0;
  int holdMs = 0, continuous = 0;
  int? previousHold, firstFrame;
  int get reps => counts[selected ?? suggestion] ?? 0;
  double confidence = 0;
  String phase = 'Move through a full rep';
  double? degrees;
  void interrupt() {
    for (final pair in cycles.values) {
      for (final c in pair) {
        c.reset();
      }
    }
    previousHold = null;
    continuous = 0;
    degrees = null;
    phase = 'Get ready';
  }

  void choose(Lift? l) {
    firstFrame = null;
    manual = l;
    detected = suggestion = null;
    confidence = 0;
    interrupt();
  }

  void update(Tracking p, int ms) {
    if (!(p.light >= 48 && p.light <= 222)) {
      interrupt();
      phase = p.lighting;
      return;
    }
    if (!p.visible) {
      interrupt();
      phase = 'Step into view';
      return;
    }
    firstFrame ??= ms;
    final sides = [Features(p, 0), Features(p, 1)];
    final hits = <Lift, double>{};
    for (final e in cycles.entries) {
      final l = e.key;
      if (manual != null && manual != l) continue;

      for (int i = 0; i < 2; i++) {
        final c = e.value[i];
        if (!c.step(sides[i], ms, manual != null)) {
          if (c.partial &&
              l == selected &&
              ms - (lastPartial[l] ?? -1000) >= 380 &&
              ms - (lastRep[l] ?? -1000) >= 380) {
            partials[l] = (partials[l] ?? 0) + 1;
            lastPartial[l] = ms;
            record(l, c, i, null);
          }
          continue;
        }
        if (ms - (lastRep[l] ?? -1000) < 380) continue;
        if (ms - (lastPartial[l] ?? -1000) < 380) {
          partials[l] = (partials[l] ?? 1) - 1;
          lastPartial.remove(l);
          if (events[l]?.lastOrNull?["full"] == false) events[l]!.removeLast();
        }
        lastRep[l] = ms;
        counts[l] = (counts[l] ?? 0) + 1;
        record(l, c, i, counts[l]);
        if (c.detail != null) {
          (details[l] ??= {})[counts[l].toString()] = c.detail!;
        }
        double score = .52 + .43 * c.score;
        if (l.pattern == Pattern.curl && manual == null) {
          score = c.votes >= 2 && c.gripVotes / c.votes >= .75
              ? score * .91
              : .48;
        }
        hits[l] = score;
      }
    }
    final hold = sides
        .where(
          (f) =>
              f.quality(Lift.plank) >= .45 &&
              f.matches(Lift.plank, false, false),
        )
        .toList();
    if (hold.isNotEmpty && (manual == null || manual == Lift.plank)) {
      final gap = ms - (previousHold ?? ms);
      if (gap > 0 && gap <= 350) {
        continuous += gap;
        holdMs += gap;
      } else {
        continuous = 0;
      }
      previousHold = ms;
      if (continuous >= 2500 && detected == null && manual == null) {
        detected = Lift.plank;
        confidence = .5 + .43 * hold.first.quality(Lift.plank);
      }
    } else {
      previousHold = null;
      continuous = 0;
    }
    if (manual == null && hits.isNotEmpty) {
      final ranked = hits.keys.toList()
        ..sort((a, b) => hits[b]!.compareTo(hits[a]!));
      final best = ranked.first;
      if (detected == null || detected == Lift.plank || detected == best) {
        suggestion = best;
        confidence = hits[best]!;
        if (ranked.length > 1 && confidence - hits[ranked[1]]! < .09) {
          confidence = .48;
        }
        if (confidence >= .71) {
          detected = best;
        } else if (detected != best) {
          detected = null;
        }
      }
    }
    final l = selected;
    if (l == null) {
      degrees = null;
      phase = suggestion == null
          ? (ms - firstFrame! > 5500
                ? 'No clear match • select above'
                : 'Complete one rep or hold a plank')
          : suggestion!.pattern == Pattern.curl
          ? 'Choose curl grip above'
          : 'Uncertain • choose exercise above';
    } else if (l.timed) {
      degrees = null;
      phase = previousHold == null
          ? 'Align shoulders, hips and ankles'
          : 'Holding';
    } else {
      final pair = cycles[l]!;
      final c =
          pair[1].degrees != null &&
              (pair[0].degrees == null || pair[1].stage > pair[0].stage)
          ? pair[1]
          : pair[0];
      phase = c.phase;
      degrees = c.degrees;
    }
  }
}
