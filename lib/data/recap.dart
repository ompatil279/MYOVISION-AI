import '../vision/motion.dart';
import 'journal.dart';

// UTC midnight is a calendar index here. Local days need not last 24 hours.
int dayIndex(DateTime date) {
  final d = date.toLocal();
  return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

class WeekRecap {
  WeekRecap(Iterable<Entry> entries, DateTime now, {this.offset = 0}) {
    days = List.generate(7, (_) => <Entry>[]);
    final today = dayIndex(now);
    first = today - now.toLocal().weekday + 1 - 7 * offset;
    for (final e in entries) {
      if (e.time.isAfter(now)) continue;
      final index = dayIndex(e.time) - first;
      if (index >= 0 && index < 7) days[index].add(e);
      if (index >= -7 &&
          index < (offset == 0 ? now.toLocal().weekday : 7) - 7) {
        previous.add(e);
      }
    }
  }
  WeekRecap.month(Iterable<Entry> entries, DateTime now, {this.offset = 0}) {
    final d = now.toLocal();
    final start = DateTime(d.year, d.month - offset);
    first = dayIndex(start);
    final prior = dayIndex(DateTime(start.year, start.month - 1));
    final length = dayIndex(DateTime(start.year, start.month + 1)) - first;
    days = List.generate(length, (_) => <Entry>[]);
    final end = offset == 0 ? (prior + d.day).clamp(prior, first) : first;
    for (final e in entries) {
      if (e.time.isAfter(now)) continue;
      final day = dayIndex(e.time);
      if (day >= first && day < first + length) days[day - first].add(e);
      if (day >= prior && day < end) previous.add(e);
    }
  }

  Map<String, int> get frequency {
    final seen = <String, Set<int>>{};
    for (final e in current) {
      if (result(e) > 0) {
        (seen[e.lift.primary] ??= <int>{}).add(dayIndex(e.time));
      }
    }
    return {for (final group in seen.entries) group.key: group.value.length};
  }

  final int offset;
  late final int first;
  late List<List<Entry>> days;
  final previous = <Entry>[];
  List<Entry> get current => days.expand((x) => x).toList();
  int get active => days.where((d) => d.isNotEmpty).length;
  DateTime date(int i) => DateTime.fromMillisecondsSinceEpoch(
    (first + i) * Duration.millisecondsPerDay,
    isUtc: true,
  );
}

int result(Entry e) => e.lift.timed ? e.seconds : e.reps;
Map<Lift, Entry> bestSets(Iterable<Entry> entries) {
  final best = <Lift, Entry>{};
  for (final e in entries) {
    final old = best[e.lift];
    if (result(e) > 0 &&
        (old == null ||
            result(e) > result(old) ||
            (result(e) == result(old) && e.time.isBefore(old.time)))) {
      best[e.lift] = e;
    }
  }
  return best;
}
