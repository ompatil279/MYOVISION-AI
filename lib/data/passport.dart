import 'dart:math';

import 'journal.dart';
import 'motion_archive.dart';
import '../vision/motion.dart';
import '../vision/motion_profile.dart';

class SessionMark {
  SessionMark(this.entry, this.profile, this.prompts, this.effort, this.target);
  final Entry entry;
  final MotionProfile profile;
  final List<String> prompts;
  final int? effort, target;
  double spread(bool range) {
    final median = range ? profile.median.span : profile.median.ms;
    final deviations =
        profile.reps
            .map((c) => ((range ? c.span : c.ms) - median).abs())
            .toList()
          ..sort();
    return (deviations[deviations.length ~/ 2] +
            deviations[(deviations.length - 1) ~/ 2]) /
        2;
  }
}

Future<List<SessionMark>> marks(Journal j, Lift lift, DateTime after) async {
  final result = <SessionMark>[];
  for (final e
      in j.entries
          .where((e) => e.lift == lift && !e.time.isBefore(after))
          .take(120)
          .toList()) {
    final r = await j.report(e);
    if (r == null) continue;
    final cues = <String>[];
    if (r['signals']?['cues'] case final List rows) {
      for (final row in rows.whereType<Map>()) {
        if (row['title'] is String && row['title'] != 'Steadier movement') {
          cues.add(row['title']);
        }
      }
    }
    for (final p in profilesFor(lift, e.time, r)) {
      result.add(SessionMark(e, p, cues, r['effort'], r['plannedTarget']));
    }
  }
  return result;
}

Map<String, int> promptTotals(List<SessionMark> rows) {
  final map = <String, int>{};
  for (final s in rows) {
    for (final title in s.prompts) {
      map.update(title, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return map;
}

String progressCsv(List<SessionMark> rows) {
  if (rows.isEmpty ||
      rows.any((s) => s.profile.key != rows.first.profile.key)) {
    throw StateError('Choose matched sets');
  }
  return [
    'local_date,exercise,side,external_kg,eligible_reps,median_range_deg,range_mad_deg,median_ms,timing_mad_ms,goal,completed,effort,prompts',
    for (final x in rows)
      [
        x.entry.time.toIso8601String(),
        x.entry.lift.name,
        x.profile.side,
        x.profile.key.load,
        x.profile.reps.length,
        x.profile.median.span,
        x.spread(true),
        x.profile.median.ms,
        x.spread(false),
        x.target ?? '',
        x.entry.reps,
        x.effort ?? '',
        x.prompts.length,
      ].join(','),
  ].join('\r\n');
}

double relativeBar(double value, List<double> all) {
  final high = all.fold<double>(0, max);
  return high > 0 ? (value / high).clamp(0, 1) : 0;
}
