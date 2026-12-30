import 'dart:collection';

import '../vision/motion.dart';
import 'journal.dart';
import 'routine.dart';

DateTime localDay(DateTime time) {
  final d = time.toLocal();
  return DateTime(d.year, d.month, d.day);
}

/// A calendar comparison, never a claim that a specific routine was launched.
class DayProgress {
  DayProgress._(this.plan, this.results);
  final List<PlannedSet> plan;
  final List<int?> results;
  int get logged => results.whereType<int>().length;
  int get met => [
    for (int i = 0; i < plan.length; i++)
      if ((results[i] ?? 0) >= plan[i].target) i,
  ].length;
  List<PlannedSet> get unlogged => [
    for (int i = 0; i < plan.length; i++)
      if (results[i] == null) plan[i],
  ];
  String get summary => '$logged/${plan.length} matched · $met targets met';
  String line(int i) {
    final step = plan[i], value = results[i];
    return value == null
        ? '${step.description} · unlogged'
        : '${step.lift.title} · $value / ${step.target} ${step.unit}';
  }
}

Map<DateTime, DayProgress> compareSchedule(
  Schedule schedule,
  Iterable<Entry> records,
) {
  final byDate = <DateTime, List<Entry>>{};
  for (final e in records) {
    final day = localDay(e.time);
    if (schedule.containsKey(day)) {
      (byDate[day] ??= []).add(e);
    }
  }
  final out = <DateTime, DayProgress>{};
  for (final item in schedule.entries) {
    final queues = <Lift, Queue<int>>{};
    final rows = byDate[item.key] ?? [];
    rows.sort((a, b) => a.time.compareTo(b.time));
    for (final row in rows) {
      final n = row.lift.timed ? row.seconds : row.reps;
      if (n >= 0) {
        (queues[row.lift] ??= Queue<int>()).add(n);
      }
    }
    out[item.key] = DayProgress._(item.value, [
      for (final step in item.value)
        if (queues[step.lift]?.isNotEmpty == true)
          queues[step.lift]!.removeFirst()
        else
          null,
    ]);
  }
  return out;
}
