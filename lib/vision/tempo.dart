enum Pace {
  faster('Faster than target', 'Try a slower rep.'),
  matched('On pace', 'On pace.'),
  slower('Slower than target', 'Longer than target. Keep control.');

  const Pace(this.label, this.tip);
  final String label, tip;
}

const tempos = [0, 2, 3, 4, 5, 6];

/// A user-chosen whole-cycle comparison. Never changes form or rep validity.
Pace? paceFor(Map? event, int target) {
  if (target == 0 ||
      !tempos.contains(target) ||
      event == null ||
      event['full'] != true ||
      event['tracked'] != true) {
    return null;
  }
  final q = event['quality'], ms = event['ms'];
  if (q is! num || !q.isFinite || q < .8 || q > 1 || ms is! int || ms <= 0) {
    return null;
  }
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
