import 'package:material_ui/material_ui.dart';

import '../data/plan_progress.dart';
import 'design.dart';

class WeekPlan extends StatefulWidget {
  const WeekPlan(this.progress, this.today, {super.key});
  final Map<DateTime, DayProgress> progress;
  final DateTime today;
  @override
  State<WeekPlan> createState() => _WeekPlanState();
}

class _WeekPlanState extends State<WeekPlan> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final today = localDay(widget.today);
    final days = List.generate(
      7,
      (i) => DateTime(
        today.year,
        today.month,
        today.day + 1 - today.weekday + offset * 7 + i,
      ),
    );
    final due = days
        .where((day) => !day.isAfter(today))
        .map((d) => widget.progress[d])
        .whereType<DayProgress>();
    final targets = due.fold<int>(0, (n, p) => n + p.plan.length);
    final hits = due.fold<int>(0, (n, p) => n + p.met);
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return TrainingSurface(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                onPressed: () => setState(() => offset--),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  dates.formatMediumDate(days.first),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: () => setState(() => offset++),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Text(
            targets == 0 ? 'No targets due' : '$hits of $targets targets met',
            style: theme.textTheme.titleLarge,
          ),
          if (targets > 0) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: hits / targets,
              semanticsLabel: 'Weekly targets met',
            ),
            const SizedBox(height: 8),
            const Text('Estimated from same-day sets. Future days excluded.'),
          ],
          const SizedBox(height: 12),
          for (final day in days)
            if (widget.progress[day] case final p?)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  day.isAfter(today)
                      ? Icons.schedule
                      : p.met == p.plan.length
                      ? Icons.check_circle_outline
                      : Icons.calendar_month,
                  color: theme.colorScheme.primary,
                ),
                title: Text(dates.formatMediumDate(day)),
                subtitle: Text(
                  day.isAfter(today)
                      ? '${p.plan.length} upcoming sets'
                      : p.summary,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, p.plan),
              ),
          if (!days.any(widget.progress.containsKey))
            const Text('No sessions scheduled this week.'),
          if (offset != 0)
            TextButton(
              onPressed: () => setState(() => offset = 0),
              child: const Text('Back to this week'),
            ),
        ],
      ),
    );
  }
}
