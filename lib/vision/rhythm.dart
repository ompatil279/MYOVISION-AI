import 'tempo.dart';

/// Each attempt keeps its position. A missing measurement breaks a streak.
enum Beat { partial, unknown, quick, slow, steady, measured }

Beat classifyBeat(Map row, int target, int lowering) {
  if (row['full'] == false) return Beat.partial;
  if (!eligibleCycle(row)) return Beat.unknown;
  if (!tempos.contains(target) || target == 0) return Beat.measured;
  final whole = paceFor(row, target);
  if (whole == Pace.faster) return Beat.quick;
  if (whole == Pace.slower) return Beat.slow;
  if (lowering > 0) {
    return switch (loweringPace(row, target, lowering)) {
      Pace.faster => Beat.quick,
      Pace.slower => Beat.slow,
      Pace.matched => Beat.steady,
      null => Beat.unknown,
    };
  }
  return Beat.steady;
}

class Rhythm {
  Rhythm(List<Map> events, int target, int lowering) {
    final times = <int>[];
    int run = 0;
    for (int i = 0; i < events.length; i++) {
      final row = events[i];
      final beat = classifyBeat(row, target, lowering);
      if (eligibleCycle(row)) times.add(row['ms'] as int);
      if (beat == Beat.steady) {
        run++;
        if (run > best) {
          best = run;
          start = i - run + 1;
        }
      } else {
        run = 0;
      }
    }
    count = times.length;
    if (count < 3) return;
    final sorted = times.toList()..sort();
    final mid = count ~/ 2;
    median = (sorted[mid] + sorted[(count - 1) ~/ 2]) / 2;
    if (count >= 6) {
      int middle(List<int> v) => (v..sort())[1];
      shift = middle(times.sublist(count - 3)) - middle(times.sublist(0, 3));
    }
  }
  int best = 0, start = 0, count = 0;
  double? median;
  int? shift;
}
