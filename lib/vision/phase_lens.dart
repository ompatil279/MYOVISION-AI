import 'tempo.dart';

/// A camera-derived split, including pauses. Never a strength or fatigue score.
class RepSplit {
  const RepSplit._(this.down, this.up, this.side, this.variation);
  final int down, up, side;
  final String? variation;

  static RepSplit? read(Map row) {
    if (!eligibleCycle(row)) return null;
    final d = row['eccMs'], u = row['conMs'], side = row['side'];
    final variation = row['variation'];
    if (d is! int ||
        u is! int ||
        d <= 0 ||
        u <= 0 ||
        d + u != row['ms'] ||
        side is! int ||
        (side != 0 && side != 1) ||
        (variation != null &&
            (variation is! String || variation.trim().isEmpty))) {
      return null;
    }
    return RepSplit._(d, u, side, variation as String?);
  }

  bool matches(RepSplit other) =>
      side == other.side && variation == other.variation;
}

class PhaseShift {
  const PhaseShift(this.lowering, this.delta);
  final bool lowering;
  final int delta;

  String get label =>
      '${lowering ? "Lowering" : "Lifting"} ${(delta.abs() / 1000).toStringAsFixed(2)} s ${delta > 0 ? "longer" : "shorter"}';
}

/// Last two vs the median of the previous three consecutive attempts.
/// Both changes must clear 200 ms and 20% in the same direction.
PhaseShift? phaseShift(List<Map> rows, int end, {bool live = false}) {
  if (end < 4 || end >= rows.length) return null;
  final window = <RepSplit>[];
  for (int i = end - 4; i <= end; i++) {
    final split = RepSplit.read(rows[i]);
    if (split == null ||
        (!live && split.variation == null) ||
        (window.isNotEmpty && !window.first.matches(split))) {
      return null;
    }
    window.add(split);
  }
  PhaseShift? best;
  for (final lowering in [true, false]) {
    final times = window.map((s) => lowering ? s.down : s.up).toList();
    final base = (times.take(3).toList()..sort())[1];
    final a = times[3] - base, b = times[4] - base;
    bool changed(int n) => n.abs() >= 200 && n.abs() * 5 >= base;
    if (a.sign != b.sign || !changed(a) || !changed(b)) continue;
    final delta = ((a + b) / 2).round();
    if (best == null || delta.abs() > best.delta.abs()) {
      best = PhaseShift(lowering, delta);
    }
  }
  return best;
}
