import 'dart:math';

import '../vision/biomechanics.dart';
import '../vision/motion.dart';
import '../vision/stability.dart' show profile;
import 'journal.dart';

typedef Metrics = Map<String, double?>;

const measures = <String, (String, String)>{
  'reps': ('Repetitions', ''),
  'sets': ('Sets', ''),
  'duration': ('Duration', 's'),
  'range': ('Range of motion', '°'),
  'speed': ('Movement speed', '°/s'),
  'form': ('Form score', ''),
  'stability': ('Stability', ''),
  'symmetry': ('L/R symmetry', '%'),
  'gap': ('Peak L/R gap', '°'),
  'tempo': ('Tempo consistency', '%'),
  'demand': ('Est. primary load', ''),
  'loaded': ('Est. under load', 's'),
  'con': ('Concentric', 's'),
  'ecc': ('Eccentric', 's'),
  'hold': ('Still time', 's'),
};

String stamp(DateTime t) =>
    t.toIso8601String().substring(0, 16).replaceFirst('T', ' ');
String displayValue(String key, double? value) {
  if (value == null) return '—';
  if ((key == 'duration' || key == 'loaded') && value >= 60) {
    final s = value.round();
    return '${s ~/ 60}m ${s % 60}s';
  }
  final digits = key == 'reps' || key == 'sets'
      ? 0
      : ['hold', 'con', 'ecc'].contains(key)
      ? 2
      : 1;
  return '${value.toStringAsFixed(digits)}${measures[key]!.$2}';
}

double? combine(Iterable<num?> values, {bool sum = false}) {
  final valid = values.whereType<num>().where((v) => v.isFinite).toList();
  if (valid.isEmpty) return null;
  return valid.fold<double>(0, (a, v) => a + v) / (sum ? 1 : valid.length);
}

double? _number(dynamic value) =>
    value is num && value.isFinite ? value.toDouble() : null;

class SummaryItem {
  SummaryItem(this.label, this.values, {this.muscles = const {}});
  final String label;
  final Metrics values;
  final Map<String, double> muscles;
}

class SetSummary extends SummaryItem {
  SetSummary._(
    this.id,
    this.workout,
    this.lift,
    this.time,
    this.repetitions,
    this.cycles,
    String title,
    Metrics metrics,
    Map<String, double> loads,
  ) : super(title, metrics, muscles: loads);
  final int id;
  final String workout;
  final Lift lift;
  final DateTime time;
  final List<SummaryItem> repetitions, cycles;

  factory SetSummary.read(int id, Entry entry, Report data) {
    final lift = entry.lift, joint = lift.timed ? 'Hip' : lift.joint;
    final load = data['loading'];
    final muscles = <String, double>{};
    final primary = <double>[];
    for (final g in load?['groups'] ?? []) {
      final score = _number(g[2]);
      if (score == null) continue;
      muscles[g[0]] = score;
      if (g[1] == 'primary') primary.add(score);
    }
    final cycles = <SummaryItem>[], reps = <SummaryItem>[];
    for (final side in data['performance']?['sides'] ?? []) {
      int n = 0;
      for (final row in side['rows']) {
        final flags = _number(row['flags']);
        cycles.add(
          SummaryItem(
            '${side['side']} ${lift.timed ? "window" : "cycle"} ${++n}',
            {
              for (final k in [
                'range',
                'speed',
                'con',
                'ecc',
                'hold',
                'stability',
              ])
                k: _number(row[k]),
              'form': flags == null ? null : 100 - flags,
            },
          ),
        );
      }
    }
    // Capture rep numbers from the actual counter. Independently detected
    // movement cycles may include partial returns, so keep their labels separate.
    final details = (data['repMetrics'] as Map?) ?? {};
    final clips = data['heat']?['clips'] as Map?;
    if (clips != null) {
      for (final e in clips.entries) {
        final frames = e.value as List;
        if (frames.isEmpty) continue;
        final samples = <String, List<double>>{};
        for (final f in frames) {
          for (final group in (f[2] as Map).entries) {
            final vals = (group.value as List).whereType<num>();
            if (vals.isNotEmpty) {
              (samples[group.key] ??= []).add(vals.reduce(max).toDouble());
            }
          }
        }
        final heat = {
          for (final e in samples.entries) e.key: combine(e.value)!,
        };
        final drivers = [
          for (final g in load?['groups'] ?? [])
            if (g[1] == 'primary') heat[g[0]] as num?,
        ];
        double seconds = 0, active = 0;
        for (int i = 1; i < frames.length; i++) {
          final dt = (frames[i][0] - frames[i - 1][0]) / 1000;
          if (dt > 0 && dt <= .35) {
            seconds += dt;
            if ((frames[i][2] as Map).isNotEmpty) active += dt;
          }
        }
        reps.add(
          SummaryItem(e.key == '0' ? 'Hold' : 'Rep ${e.key}', {
            'duration': _number(details[e.key]?['duration']) ?? seconds,
            'range': _number(details[e.key]?['range']),
            'speed': _number(details[e.key]?['speed']),
            'demand': combine(drivers),
            'loaded': active > 0 ? active : null,
          }, muscles: heat),
        );
      }
    }
    for (final key in details.keys) {
      if (clips?.containsKey(key) == true) continue;
      reps.add(
        SummaryItem('Rep $key', {
          for (final k in ['duration', 'speed', 'range'])
            k: _number(details[key][k]),
        }),
      );
    }
    int order(SummaryItem e) => int.tryParse(e.label.split(' ').last) ?? 0;
    reps.sort((a, b) => order(a).compareTo(order(b)));
    double? avg(String key) => combine(cycles.map((c) => c.values[key]));
    final metrics = <String, double?>{
      'sets': 1,
      'reps': entry.reps.toDouble(),
      'duration': entry.seconds.toDouble(),
      'range':
          avg('range') ??
          combine([
            for (final s in ['L', 'R'])
              _number(data['joints']?['$joint $s']?[2]),
          ]),
      for (final k in ['speed', 'form', 'con', 'ecc', 'hold']) k: avg(k),
      'stability': _number(data['stability']?['score']),
      'gap':
          profile(lift).paired &&
              data['coach']?['variation'] != 'Alternating sides'
          ? _number(data['difference']?[joint])
          : null,
      'tempo': _number(data['consistency']),
      'loaded': _number(load?['seconds']),
      'demand': combine(primary),
    };
    final gap = metrics['gap'];
    if (gap != null) {
      metrics['symmetry'] = 100 * (1 - gap / 180).clamp(0.0, 1.0);
    }
    return SetSummary._(
      id,
      data['workout'] ?? 'legacy-$id',
      lift,
      entry.time,
      reps,
      cycles,
      '#$id · ${lift.title} · ${stamp(entry.time)}',
      metrics,
      muscles,
    );
  }
}

SummaryItem aggregate(String label, List<SetSummary> sets) {
  final keys = sets.expand((s) => s.muscles.keys).toSet();
  return SummaryItem(
    label,
    {
      for (final key in measures.keys)
        key: combine(
          sets.map((s) => s.values[key]),
          sum: const ['sets', 'reps', 'duration', 'loaded'].contains(key),
        ),
    },
    muscles: {for (final k in keys) k: combine(sets.map((s) => s.muscles[k]))!},
  );
}

enum CompareBy { workout, exercise, set, rep, cycle }

List<SummaryItem> comparisons(List<SetSummary> sets, CompareBy by) {
  if (by == CompareBy.set) return sets;
  if (by == CompareBy.rep || by == CompareBy.cycle) {
    return [
      for (final s in sets)
        for (final r in by == CompareBy.rep ? s.repetitions : s.cycles)
          SummaryItem(
            '#${s.id} · ${r.label} · ${s.lift.title}',
            r.values,
            muscles: r.muscles,
          ),
    ];
  }
  final groups = <String, List<SetSummary>>{};
  for (final s in sets) {
    (groups[by == CompareBy.exercise ? s.lift.title : s.workout] ??= []).add(s);
  }
  return [
    for (final g in groups.entries)
      aggregate(
        by == CompareBy.exercise
            ? g.key
            : '${stamp(g.value.last.time)} · ${g.key.startsWith("legacy-") ? "Earlier set" : "Workout"} #${g.value.last.id}',
        g.value,
      ),
  ];
}

List<bool> activity(List<SetSummary> rows, DateTime now, int days) {
  final dates = rows
      .map((s) => DateTime(s.time.year, s.time.month, s.time.day))
      .toSet();
  return List.generate(
    days,
    (i) =>
        dates.contains(DateTime(now.year, now.month, now.day - days + 1 + i)),
  );
}

Future<List<SetSummary>> readAnalytics(Journal journal) async {
  final result = <SetSummary>[];
  // Decode one report at a time, releasing pose arrays before reading the next.
  for (final entry in journal.entries.toList()) {
    final id = journal.ids[entry];
    if (id == null) continue;
    final report = await journal.report(entry);
    result.add(SetSummary.read(id, entry, report ?? {}));
  }
  return result;
}

String analyticsCsv(List<SetSummary> sets) {
  final out = StringBuffer('\uFEFF');
  void line(Iterable<Object?> cells) {
    out.writeAll(
      cells.map((value) {
        var text = value is double
            ? value.toStringAsFixed(3)
            : value?.toString() ?? '';
        if (value is String && RegExp(r'^\s*[=+@-]').hasMatch(text)) {
          text = "'$text";
        }
        return '"${text.replaceAll('"', '""')}"';
      }),
      ',',
    );
    out.write('\r\n');
  }

  line([
    'local_time',
    'workout',
    'set_id',
    'exercise',
    'record',
    'sample',
    for (final m in measures.values) '${m.$1} ${m.$2}'.trim(),
    'muscle',
    'estimated_demand_0_100',
  ]);
  for (final s in sets) {
    void emit(String type, SummaryItem item) {
      final base = [
        s.time.toIso8601String(),
        s.workout,
        s.id,
        s.lift.title,
        type,
        item.label,
      ];
      line([
        ...base,
        for (final k in measures.keys) item.values[k],
        null,
        null,
      ]);
      for (final m in item.muscles.entries) {
        line([
          ...base.take(4),
          '${type}_muscle',
          item.label,
          ...List.filled(measures.length, null),
          m.key,
          m.value,
        ]);
      }
    }

    emit('set', s);
    for (final rep in s.repetitions) {
      emit('clip', rep);
    }
    for (final c in s.cycles) {
      emit('cycle', c);
    }
  }
  return out.toString();
}
