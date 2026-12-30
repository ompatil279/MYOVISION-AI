import 'context_key.dart';
import 'analytics.dart';
import 'journal.dart';
import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/twin.dart';

class TwinSet {
  TwinSet(this.summary, this.entry, this.heat, this.preview, [this.contextKey]);
  final MatchKey? contextKey;
  final SetSummary summary;
  final Entry entry;
  final bool heat;
  final HeatFrame? preview;
  factory TwinSet.read(int id, Entry entry, Map<String, dynamic> data) {
    final tape = data['heat'];
    final clips = tape?['clips'] as Map?;
    HeatFrame? sample;
    if (tape?['lift'] == entry.lift.name && clips != null && clips.isNotEmpty) {
      final frames = clips.values.first as List;
      if (frames.isNotEmpty && frames.every((f) => f[1].length == 36)) {
        sample = HeatFrame.read(frames[frames.length ~/ 2]);
      }
    }
    return TwinSet(
      SetSummary.read(id, entry, data),
      entry,
      sample != null,
      sample,
      matchKey(entry.lift, data),
    );
  }
}

Future<List<TwinSet>> twinHistory(Journal j) async {
  final rows = <TwinSet>[];
  for (final e in j.entries.toList()) {
    final id = j.ids[e];
    if (id != null) rows.add(TwinSet.read(id, e, await j.report(e) ?? {}));
  }
  return rows;
}

/// Newest first. Prevent future sets leaking into a historical reference.
class Reference {
  Reference(this.lift, this.twin, List<TwinSet> sets)
    : prior = sets.skip(1).where((s) => s.entry.lift == lift).take(12).toList();
  Reference.matched(this.lift, this.twin, List<TwinSet> sets)
    : prior = sets.isEmpty || sets.first.contextKey == null
          ? []
          : sets
                .skip(1)
                .where(
                  (s) =>
                      s.entry.time.isBefore(sets.first.entry.time) &&
                      s.contextKey == sets.first.contextKey,
                )
                .take(12)
                .toList();
  final Lift lift;
  final Twin twin;
  final List<TwinSet> prior;
  double? typical(String key) {
    final xs =
        prior
            .map((s) => s.summary.values[key])
            .whereType<double>()
            .where((v) => v.isFinite)
            .toList()
          ..sort();
    if (xs.length < 3) return null;
    return (xs[xs.length ~/ 2] + xs[(xs.length - 1) ~/ 2]) / 2;
  }

  double? get range => twin.arcs[lift.name] ?? typical('range');
}
