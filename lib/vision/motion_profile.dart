import 'trace_reference.dart';

/// A point is a fraction of elapsed rep time, not a shared anatomical phase.
const intervals = 40;

double _quantile(Iterable<double> values, double q) {
  final v = values.toList()..sort();
  final n = (v.length - 1) * q;
  return v[n.floor()] + (v[n.ceil()] - v[n.floor()]) * (n - n.floor());
}

class MotionCurve {
  MotionCurve._(this.angles, this.ms, this.span, this.attempt);
  final List<double> angles;
  final double ms, span;
  final int? attempt;

  static MotionCurve? read(Map row, int index) {
    if (row['ms'] is! int ||
        row['ms'] > 12000 ||
        row['side'] is! int ||
        !comparableTrace(row)) {
      return null;
    }
    final trace = row['trace'] as List;
    final ms = (row['ms'] as int).toDouble();
    int j = 1;
    final angles = List<double>.generate(intervals + 1, (i) {
      final t = ms * i / intervals;
      while (j < trace.length - 1 && trace[j][0] < t) {
        j++;
      }
      final a = trace[j - 1], b = trace[j];
      final f = (t - a[0]) / (b[0] - a[0]);
      return (a[1] + f * (b[1] - a[1])).toDouble();
    });
    final raw = trace.map<int>((p) => p[1] as int).toList()..sort();
    return MotionCurve._(angles, ms, (raw.last - raw.first).toDouble(), index);
  }

  String get title => attempt == null ? 'Set median' : 'Attempt $attempt';
  String get seconds => '${(ms / 1000).toStringAsFixed(2)} s';
}

typedef MotionKey = ({
  String lift,
  int side,
  String variation,
  String view,
  String setup,
  num load,
});

class MotionProfile {
  MotionProfile._(this.time, this.key, this.reps, this.total) {
    List<double> line(double q) => List.generate(
      intervals + 1,
      (i) => _quantile(reps.map((r) => r.angles[i]), q),
    );
    median = MotionCurve._(
      line(.5),
      _quantile(reps.map((r) => r.ms), .5),
      _quantile(reps.map((r) => r.span), .5),
      null,
    );
    low = line(.25);
    high = line(.75);
  }
  final DateTime time;
  final MotionKey key;
  final List<MotionCurve> reps;
  final int total;
  late final MotionCurve median;
  late final List<double> low, high;
  String get side => key.side == 0 ? 'Left' : 'Right';

  static List<MotionProfile> parse(
    DateTime time,
    String lift,
    Map? report, {
    required String body,
    required Set<String> weighted,
  }) {
    if (report == null || report['eventVersion'] != 1) return [];
    final rows = report['events'], view = report['view'];
    final loading = report['loading'];
    final setup =
        report['motionSetup'] ?? (loading is Map ? loading['setup'] : null);
    final load = report['resistance'] ?? (setup == body ? 0 : null);
    if (rows is! List ||
        view is! String ||
        !const ['Side', 'Diagonal', 'Frontal plane'].contains(view) ||
        setup is! String ||
        load is! num ||
        !load.isFinite ||
        (setup == body ? load != 0 : !weighted.contains(setup) || load <= 0)) {
      return [];
    }
    final groups = <MotionKey, List<MotionCurve>>{};
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row is! Map) continue;
      final variation = row['variation'];
      if (variation is! String || variation.trim().isEmpty) continue;
      final curve = MotionCurve.read(row, i + 1);
      if (curve == null) continue;
      final key = (
        lift: lift,
        side: row['side'] as int,
        variation: variation,
        view: view,
        setup: setup,
        load: load,
      );
      (groups[key] ??= []).add(curve);
    }
    return [
      for (final g in groups.entries)
        if (g.value.length >= 3)
          MotionProfile._(time, g.key, g.value, rows.length),
    ];
  }

  /// Called on rep completion only. Uncertain context produces no delta.
  String? feedback(
    Map event, {
    required String lift,
    required String variation,
    required String? view,
    required String setup,
    required num? load,
    required String body,
  }) {
    if (lift != key.lift ||
        event['side'] != key.side ||
        view != key.view ||
        variation != key.variation ||
        setup != key.setup ||
        (load ?? (setup == body ? 0 : null)) != key.load) {
      return null;
    }
    final rep = MotionCurve.read({...event, 'variation': variation}, 1);
    if (rep == null) return null;
    final diff = rep.span - median.span;
    final dt = rep.ms - median.ms;
    if (diff.abs() >= 5) {
      return 'Range ${diff.abs().round()}° ${diff < 0 ? "less" : "more"} vs reference';
    }
    return 'Time ${dt >= 0 ? "+" : ""}${(dt / 1000).toStringAsFixed(2)} s vs reference';
  }
}

class CurveGap {
  CurveGap(MotionCurve current, MotionCurve reference) {
    double sum = 0;
    for (int i = 0; i <= intervals; i++) {
      final d = (current.angles[i] - reference.angles[i]).abs();
      sum += d;
      if (d > largest) {
        peak = i;
        largest = d;
      }
    }
    average = sum / (intervals + 1);
  }
  int peak = 0;
  double largest = 0;
  late final double average;
}
