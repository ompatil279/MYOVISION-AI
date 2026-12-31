import 'dart:convert';

import '../vision/motion.dart';

class PlannedSet {
  const PlannedSet(this.lift, this.target, {this.restAfter});
  static const rests = [30, 45, 60, 90, 120, 180];
  final int? restAfter;
  final Lift lift;
  final int target;
  String get unit => lift.timed ? 's' : 'reps';
  String get spokenPreview {
    final unit = lift.timed ? 'second' : 'rep';
    return 'Up next. ${lift.title}. $target $unit${target == 1 ? "" : "s"}.';
  }

  String get description => '${lift.title} · $target $unit';
  static const limit = 60;
  static String encode(List<PlannedSet> items) {
    if (items.length > limit ||
        items.any(
          (s) =>
              s.target < 1 ||
              s.target > 999 ||
              (s.restAfter != null && !rests.contains(s.restAfter)),
        )) {
      throw ArgumentError('Invalid routine');
    }
    return jsonEncode([
      for (final s in items) [s.lift.name, s.target, ?s.restAfter],
    ]);
  }

  static List<PlannedSet> decode(String? raw) {
    if (raw == null) return const [];
    try {
      final data = jsonDecode(raw);
      if (data is! List || data.length > limit) return const [];
      final result = <PlannedSet>[];
      for (final item in data) {
        if (item case [String key, int n, ...final extra]
            when n >= 1 && n <= 999) {
          if (extra.isNotEmpty &&
              (extra.length != 1 ||
                  extra.first is! int ||
                  !rests.contains(extra.first))) {
            continue;
          }
          final lift = Lift.values.where((l) => l.name == key).firstOrNull;
          if (lift != null) {
            result.add(PlannedSet(lift, n, restAfter: extra.firstOrNull));
          }
        }
      }
      return List.unmodifiable(result);
    } on FormatException {
      return const [];
    }
  }
}

class Checkpoint {
  Checkpoint(this.id, List<PlannedSet> steps, List<int> results, this.restUntil)
    : plan = List.unmodifiable(steps),
      done = List.unmodifiable(results);
  final String id;
  final List<PlannedSet> plan;
  final List<int> done;
  final int restUntil;
  PlannedSet get next => plan[done.length];
  int remaining(int now) => ((restUntil - now) / 1000).ceil().clamp(0, 3600);
  String encode() => jsonEncode([id, PlannedSet.encode(plan), done, restUntil]);
  static Checkpoint? read(String? raw) {
    if (raw == null) return null;
    try {
      if (jsonDecode(raw) case [
        String id,
        String steps,
        List results,
        int deadline,
      ]) {
        final plan = PlannedSet.decode(steps);
        if (id.isEmpty ||
            plan.length <= results.length ||
            PlannedSet.encode(plan) != steps ||
            results.any((n) => n is! int || n < 0)) {
          return null;
        }
        return Checkpoint(id, plan, results.cast<int>(), deadline);
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}

typedef Schedule = Map<DateTime, List<PlannedSet>>;

class CalendarPlan {
  static const templates = {
    'Push': [Lift.push, Lift.press],
    'Pull': [Lift.row, Lift.curl],
    'Legs': [Lift.squat, Lift.lunge, Lift.calf],
    'Upper': [Lift.push, Lift.row],
    'Lower': [Lift.deadlift, Lift.squat],
    'Full body': [Lift.squat, Lift.row, Lift.push],
    'Bodyweight': [Lift.lunge, Lift.push, Lift.plank],
  };
  static String encode(Schedule days) {
    if (days.length > 104 || days.values.any((v) => v.isEmpty)) {
      throw ArgumentError('Check programme length');
    }
    return jsonEncode({
      for (final e in days.entries)
        e.key.toIso8601String(): PlannedSet.encode(e.value),
    });
  }

  static Schedule read(String? raw) {
    if (raw == null) return const {};
    try {
      final rows = jsonDecode(raw);
      if (rows is! Map || rows.length > 104) return const {};
      final out = <DateTime, List<PlannedSet>>{};
      for (final e in rows.entries) {
        final date = DateTime.tryParse(e.key);
        if (date == null ||
            date.isUtc ||
            date != DateTime(date.year, date.month, date.day) ||
            e.value is! String) {
          continue;
        }
        final list = PlannedSet.decode(e.value);
        if (list.isNotEmpty && PlannedSet.encode(list) == e.value) {
          out[date] = list;
        }
      }
      return Map.unmodifiable(out);
    } on FormatException {
      return const {};
    }
  }

  static Schedule add(
    Schedule old,
    DateTime start,
    List<PlannedSet> list,
    int weeks, {
    DateTime? move,
  }) {
    if (weeks < 1 || weeks > 8 || list.isEmpty) throw ArgumentError();
    final days = {...old}..remove(move);
    for (int i = 0; i < weeks; i++) {
      final day = DateTime(start.year, start.month, start.day + i * 7);
      if (days.containsKey(day)) throw StateError('Date already scheduled');
      days[day] = List.unmodifiable(list);
    }
    return days;
  }
}
