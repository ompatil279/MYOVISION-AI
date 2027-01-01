enum Pace {
  faster('Faster than target', 'Try a slower rep.'),
  matched('On pace', 'On pace.'),
  slower('Slower than target', 'Longer than target. Keep control.');

  const Pace(this.label, this.tip);
  final String label, tip;
}

const tempos = [0, 2, 3, 4, 5, 6];

bool eligibleCycle(Map? event) {
  if (event == null || event['full'] != true || event['tracked'] != true) {
    return false;
  }
  final q = event['quality'], ms = event['ms'];
  return q is num && q.isFinite && q >= .8 && q <= 1 && ms is int && ms > 0;
}

/// A user-chosen whole-cycle comparison. Never changes form or rep validity.
Pace? paceFor(Map? event, int target) {
  if (target == 0 || !tempos.contains(target) || !eligibleCycle(event)) {
    return null;
  }
  final ms = event!['ms'] as int;
  final delta = ms - 1000 * target;
  if (delta.abs() <= target * 150) return Pace.matched;
  return delta < 0 ? Pace.faster : Pace.slower;
}

String? paceSummary(Iterable<Map> events, int target) {
  if (target == 0 || !tempos.contains(target)) return null;
  final assessed = events
      .map((e) => paceFor(e, target))
      .whereType<Pace>()
      .toList();
  if (assessed.isEmpty) return 'Tempo · no eligible full reps';
  final on = assessed.where((p) => p == Pace.matched).length;
  return 'Tempo · $on/${assessed.length} tracked full reps within 15% of $target s';
}

/// Phase estimates include pauses and use the turning point of the joint angle.
Pace? loweringPace(Map event, int total, int lowering) {
  if (lowering < 1 || lowering >= total || paceFor(event, total) == null) {
    return null;
  }
  final down = event['eccMs'], up = event['conMs'];
  if (down is! int ||
      up is! int ||
      down <= 0 ||
      up <= 0 ||
      down + up != event['ms']) {
    return null;
  }
  final delta = down - 1000 * lowering;
  if (delta.abs() <= 150 * lowering) return Pace.matched;
  return delta < 0 ? Pace.faster : Pace.slower;
}

({String label, String speech})? tempoCue(Map event, int total, int lowering) {
  final whole = paceFor(event, total);
  if (whole == null) return null;
  final down = loweringPace(event, total, lowering);
  if (down != null && down != Pace.matched) {
    final fast = down == Pace.faster;
    return (
      label:
          'Lowering · ${(event["eccMs"] / 1000).toStringAsFixed(1)} / $lowering s',
      speech: fast
          ? 'Lower more slowly.'
          : 'Longer lowering phase. Keep control.',
    );
  }
  return (
    label:
        '${whole.label} · ${(event["ms"] / 1000).toStringAsFixed(1)} / $total s',
    speech: whole.tip,
  );
}
