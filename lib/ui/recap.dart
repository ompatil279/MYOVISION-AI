import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/recap.dart';
import 'metrics.dart';
import 'live.dart' show clock;

class Recap extends StatefulWidget {
  const Recap(this.journal, {super.key});
  final Journal journal;
  @override
  State<Recap> createState() => _RecapState();
}

class _RecapState extends State<Recap> {
  int offset = 0;
  bool monthly = false;
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  Future<void> open(Entry e) async {
    try {
      final r = await widget.journal.report(e);
      if (!mounted) return;
      if (r != null) {
        await showMetrics(context, r);
        return;
      }
    } catch (_) {
      if (!mounted) return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Movement details unavailable for this set.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final history = widget.journal.entries
        .where((e) => !e.time.isAfter(now))
        .toList();
    final unit = monthly ? 'month' : 'week';
    final week = monthly
        ? WeekRecap.month(history, now, offset: offset)
        : WeekRecap(history, now, offset: offset);
    final best = bestSets(history);
    final theme = Theme.of(context);
    final current = week.current;
    final prev = week.previous;
    int time(List<Entry> rows) => rows.fold(0, (a, b) => a + b.seconds);
    int reps(List<Entry> rows) => rows.fold(0, (a, b) => a + b.reps);
    Widget metric(String label, int a, int b, {bool duration = false}) {
      String format(int x) => duration ? clock(x) : '$x';
      final diff = a - b;
      return ListTile(
        title: Text(label),
        trailing: Text(format(a), style: theme.textTheme.titleLarge),
        subtitle: Text(
          prev.isEmpty
              ? 'No earlier sets in comparison period'
              : diff == 0
              ? 'Same as last $unit'
              : '${diff > 0 ? "+" : "−"}${format(diff.abs())} vs previous $unit',
        ),
      );
    }

    Widget tile(Entry e) => ListTile(
      title: Text(e.lift.title),
      subtitle: Text(
        '${day(e.time.toLocal())} · ${e.lift.timed ? "${e.seconds}s hold" : "${e.reps} reps · ${clock(e.seconds)}"}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => open(e),
    );
    return Scaffold(
      appBar: AppBar(title: Text(monthly ? 'Monthly review' : 'Weekly review')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              children: [
                for (final choice in [false, true])
                  ChoiceChip(
                    label: Text(choice ? 'Month' : 'Week'),
                    selected: monthly == choice,
                    onSelected: (_) => setState(() {
                      monthly = choice;
                      offset = 0;
                    }),
                  ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous $unit',
                  onPressed: history.any((e) => dayIndex(e.time) < week.first)
                      ? () => setState(() => offset++)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${day(week.date(0))} – ${day(week.date(week.days.length - 1))}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next $unit',
                  onPressed: offset > 0 ? () => setState(() => offset--) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Text(
              offset == 0
                  ? monthly
                        ? 'Previous month through day ${now.day} or month end'
                        : 'Compared through the same weekday last week'
                  : 'Compared with the previous full $unit',
              textAlign: TextAlign.center,
            ),
            Card(
              child: Column(
                children: [
                  metric(
                    'Active days',
                    week.active,
                    prev.map((e) => dayIndex(e.time)).toSet().length,
                  ),
                  metric('Saved sets', current.length, prev.length),
                  metric('Full reps', reps(current), reps(prev)),
                  metric(
                    'Active time',
                    time(current),
                    time(prev),
                    duration: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (week.active > 0)
              Card(
                child: ExpansionTile(
                  title: const Text('Primary muscle days'),
                  subtitle: const Text(
                    'Based on exercise categories with full reps or holds. Each day counts once per group.',
                  ),
                  children: [
                    for (final item in week.frequency.entries)
                      ListTile(
                        title: Text(item.key),
                        trailing: Text('${item.value} / ${week.active}'),
                        subtitle: LinearProgressIndicator(
                          value: item.value / week.active,
                        ),
                      ),
                  ],
                ),
              ),
            Text('Daily log', style: theme.textTheme.titleLarge),
            for (int i = 0; i < week.days.length; i++)
              ExpansionTile(
                key: ValueKey(week.first + i),
                enabled: week.days[i].isNotEmpty,
                title: Text(
                  monthly
                      ? day(week.date(i))
                      : [
                          'Monday',
                          'Tuesday',
                          'Wednesday',
                          'Thursday',
                          'Friday',
                          'Saturday',
                          'Sunday',
                        ][i],
                ),
                subtitle: Text(
                  week.days[i].isEmpty
                      ? '—'
                      : '${week.days[i].length} sets · ${clock(time(week.days[i]))}',
                ),
                children: week.days[i].map(tile).toList(),
              ),
            const SizedBox(height: 20),
            Text('All-time best sets', style: theme.textTheme.titleLarge),
            const Text(
              'Highest full rep count or longest plank per exercise. Loads, variations and technique may differ. Tap a set to see its report.',
            ),
            ...best.values.map(tile),
          ],
        ),
      ),
    );
  }
}
