import '../vision/motion.dart';
import '../vision/rhythm.dart';
import '../vision/tempo.dart';
import 'journal.dart';

/// A compact event summary. Never retain clips or joint trajectories.
class PaceSet {
  const PaceSet._(
    this.time,
    this.median,
    this.count,
    this.variation,
    this.load,
    this.view,
    this.within,
  );
  final DateTime time;
  final int count, within;
  final double median;
  final String variation;
  final num? load;
  final String? view;

  static PaceSet? read(DateTime time, Map? report) {
    if (report == null ||
        report['eventVersion'] != 1 ||
        report['events'] is! List) {
      return null;
    }
    final rows = (report['events'] as List)
        .whereType<Map>()
        .where(eligibleCycle)
        .toList();
    final median = Rhythm(rows, 0, 0).median;
    if (median == null) return null;
    final names = rows.map((r) => r['variation']).toSet();
    if (names.length != 1 ||
        names.first is! String ||
        names.first.toString().trim().isEmpty) {
      return null;
    }
    final load = report['resistance'], view = report['view'];
    final within = rows
        .where((r) => (r['ms'] - median).abs() <= median * .15)
        .length;
    return PaceSet._(
      time,
      median,
      rows.length,
      names.first as String,
      load is num && load.isFinite && load >= 0 ? load : null,
      view is String && view.isNotEmpty ? view : null,
      within,
    );
  }

  int? get target {
    final n = (median / 1000).round();
    if (n == 0 || !tempos.contains(n) || (median - n * 1000).abs() > 150 * n) {
      return null;
    }
    return n;
  }

  String? mismatch(PaceSet other) {
    if (variation != other.variation) return 'Different exercise variations';
    if (load == null || other.load == null) return 'Load unrecorded';
    if (load != other.load) return 'Different resistance';
    if (view == null || other.view == null) return 'View unconfirmed';
    if (view != other.view) return 'Different camera views';
    return null;
  }
}

Future<List<PaceSet>> paceHistory(Journal j, Lift lift) async {
  if (lift.timed) return const [];
  final sets = <PaceSet>[];
  final entries = j.entries.where((e) => e.lift == lift).take(20).toList();
  for (final e in entries) {
    final set = PaceSet.read(e.time, await j.report(e));
    if (set != null) sets.add(set);
    if (sets.length == 8) break;
  }
  return sets;
}
