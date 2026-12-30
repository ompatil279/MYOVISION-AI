import 'dart:convert';

import '../vision/motion.dart';

class PlannedSet {
  const PlannedSet(this.lift, this.target);
  final Lift lift;
  final int target;
  String get unit => lift.timed ? 's' : 'reps';
  String get description => '${lift.title} · $target $unit';
  static const limit = 60;
  static String encode(List<PlannedSet> items) {
    if (items.length > limit ||
        items.any((s) => s.target < 1 || s.target > 999)) {
      throw ArgumentError('Invalid routine');
    }
    return jsonEncode([
      for (final s in items) [s.lift.name, s.target],
    ]);
  }

  static List<PlannedSet> decode(String? raw) {
    if (raw == null) return const [];
    try {
      final data = jsonDecode(raw);
      if (data is! List || data.length > limit) return const [];
      final result = <PlannedSet>[];
      for (final item in data) {
        if (item case [String key, int n] when n >= 1 && n <= 999) {
          final lift = Lift.values.where((l) => l.name == key).firstOrNull;
          if (lift != null) result.add(PlannedSet(lift, n));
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
