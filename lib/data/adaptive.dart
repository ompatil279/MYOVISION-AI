import '../vision/loading.dart';
import '../vision/motion.dart';
import 'journal.dart';
import 'routine.dart';

enum FocusArea { balanced, upper, lower }

enum CheckIn { usual, lighter, rest }

typedef Observation = ({Entry entry, Map<String, dynamic> report});
typedef Suggestion = ({PlannedSet step, String reason});

/// Inputs are newest first. Limit to one observation per local training day.
List<Suggestion> suggest(
  FocusArea focus,
  Setup setup,
  CheckIn today,
  List<Observation> history,
  double? kg,
) {
  if (today == CheckIn.rest) return [];
  final pair = setup == Setup.pair;
  final lifts = switch (focus) {
    FocusArea.balanced =>
      pair
          ? [Lift.squat, Lift.row, Lift.press]
          : [Lift.squat, Lift.push, Lift.plank],
    FocusArea.upper =>
      pair ? [Lift.row, Lift.press, Lift.curl] : [Lift.push, Lift.plank],
    FocusArea.lower => [Lift.squat, Lift.lunge, Lift.calf],
  };
  return lifts.map((lift) {
    final days = <DateTime, Observation>{};
    for (final row in history) {
      final e = row.entry, r = row.report;
      final load = r['loading'], coach = r['coach'];
      if (e.lift != lift ||
          load is! Map ||
          load['setup'] != setup.label ||
          coach is! Map ||
          coach['variation'] != 'Standard' ||
          (pair
              ? kg == null || !kg.isFinite || kg <= 0 || r['resistance'] != kg
              : (r['resistance'] ?? 0) != 0)) {
        continue;
      }
      final t = e.time.toLocal();
      final n = lift.timed ? e.seconds : e.reps;
      if (n < 1 || n > 999) continue;
      days.putIfAbsent(DateTime(t.year, t.month, t.day), () => row);
      if (days.length == 3) break;
    }
    final counts = days.values
        .map((o) => lift.timed ? o.entry.seconds : o.entry.reps)
        .toList();
    int target = counts.firstOrNull ?? (lift.timed ? 15 : 5);
    String reason = counts.isEmpty ? 'Starter target' : 'Last matched set';
    if (counts.isNotEmpty) {
      final last = days.values.first.report;
      if ((last['effort'] ?? 0) >= 9 || (last['partialReps'] ?? 0) > 0) {
        target = (target * .85).floor();
        reason = 'Reduced after high effort or partial reps';
      } else if (counts.length == 3 && counts.toSet().length == 1) {
        final easy = days.values.every((o) {
          final effort = o.report['effort'];
          return effort is int &&
              effort >= 1 &&
              effort <= 6 &&
              o.report['partialReps'] == 0;
        });
        reason = 'Same count on 3 days';
        if (easy && today == CheckIn.usual && target < 999) {
          target++;
          reason += ' · low reported effort, try +1';
        }
      }
    }
    if (today == CheckIn.lighter) {
      target = (target * .75).floor();
      reason += ' · lighter today';
    }
    return (step: PlannedSet(lift, target.clamp(1, 999)), reason: reason);
  }).toList();
}

Future<List<Observation>> recentSets(Journal j, DateTime now) async {
  final rows = <Observation>[];
  for (final e in j.entries.take(60)) {
    if (e.time.isAfter(now) ||
        now.difference(e.time) > const Duration(days: 42)) {
      continue;
    }
    final report = await j.report(e);
    if (report != null) {
      rows.add((
        entry: e,
        report: {
          'effort': report['effort'],
          'partialReps': report['partialReps'],
          'resistance': report['resistance'],
          'loading': report['loading'],
          'coach': report['coach'],
        },
      ));
    }
  }
  return rows;
}
