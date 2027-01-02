import '../vision/motion.dart';
import 'journal.dart';
import 'local_log.dart';
import 'routine.dart';

enum SetRole {
  warmup('Warm-up'),
  work('Working'),
  drop('Drop set'),
  pause('Rest-pause');

  const SetRole(this.label);
  final String label;
}

class BlockStep {
  BlockStep(this.lift, this.target, this.role, this.kg, this.rest);
  Lift lift;
  int target;
  SetRole role;
  num? kg;
  int? rest;
  PlannedSet get plan => PlannedSet(lift, target, restAfter: rest);
  Map<String, dynamic> encode() => {
    'lift': lift.name,
    'target': target,
    'role': role.name,
    'kg': kg,
    'rest': rest,
  };
  factory BlockStep.decode(Map r) => BlockStep(
    Lift.values.byName(r['lift']),
    r['target'],
    SetRole.values.byName(r['role']),
    r['kg'],
    r['rest'],
  );
}

typedef Review = ({int n, int effort, int target});
({int target, String reason})? propose(BlockStep s, List<Review> history) {
  if (s.kg == null || s.role != SetRole.work || history.isEmpty) return null;
  final recent = history.first;
  if (recent.effort >= 9 || recent.n < recent.target) {
    return (
      target: (recent.target - 1).clamp(1, 999),
      reason: 'Last matched target was missed or effort was 9–10. Reduce the target by one if comfortable.',
    );
  }
  if (history.length >= 2 &&
      history
          .take(2)
          .every(
            (r) =>
                r.n >= r.target && r.effort <= 7 && r.target == recent.target,
          )) {
    return (
      target: (recent.target + 1).clamp(1, 999),
      reason: 'Two matched working sets met the same target at effort 7 or lower. Optional extra rep or second at the same load.',
    );
  }
  return (
    target: recent.target,
    reason: 'Repeat the latest target at the same recorded load.',
  );
}

List<Review> comparableHistory(List<Map> sessions, BlockStep step) {
  final rows = <Review>[];
  final ordered = [...sessions]
    ..sort((a, b) => ((b['logged'] ?? 0) as int).compareTo(a['logged'] ?? 0));
  for (final session in ordered) {
    for (final row in (session['steps'] as List).reversed) {
      if (row['lift'] == step.lift.name &&
          row['role'] == step.role.name &&
          row['actualKg'] == step.kg &&
          row['done'] is int &&
          row['effort'] is int) {
        rows.add((
          n: row['done'] as int,
          effort: row['effort'] as int,
          target: row['target'] as int,
        ));
        break;
      }
    }
  }
  return rows;
}

Future<void> updateSession(Journal j, String id, void Function(Map row) fn) =>
    j.amend(
      Book.programs,
      (items) => fn(items.firstWhere((r) => r['id'] == id)),
    );
Future<void> reconcile(Journal j, Map session) async {
  if (session['run'] == null) return;
  final reports = <int, Entry>{};
  for (final e in j.entries) {
    if (e.time.millisecondsSinceEpoch < session['started'] - 1000) break;
    final r = await j.report(e);
    if (r?['workout'] == session['run'] && r?['stepIndex'] is int) {
      reports[r!['stepIndex']] = e;
    }
  }
  if (reports.isEmpty) return;
  await updateSession(j, session['id'], (stored) {
    for (final entry in reports.entries) {
      final e = entry.value;
      final row = stored['steps'][entry.key];
      if (row['lift'] == e.lift.name && row['done'] == null) {
        row['done'] = e.lift.timed ? e.seconds : e.reps;
        row['source'] = 'Camera';
      }
    }
  });
}
