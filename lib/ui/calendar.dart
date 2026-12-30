import 'week_plan.dart';
import '../data/plan_progress.dart';

import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/routine.dart';
import 'design.dart';

class ProgramCalendar extends StatefulWidget {
  const ProgramCalendar(this.j, this.draft, {super.key});
  final Journal j;
  final List<PlannedSet> draft;
  @override
  State<ProgramCalendar> createState() => _ProgramState();
}

class _ProgramState extends State<ProgramCalendar> {
  int period = 0;
  bool busy = false;
  Future<void> replaceDay(DateTime day) async {
    if (busy || widget.draft.isEmpty) return;
    final days = widget.j.schedule;
    final original = days[day];
    if (original == null) return;
    final label = MaterialLocalizations.of(context).formatFullDate(day);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Replace this session?'),
        content: Text(
          '$label\n${original.length} scheduled → ${widget.draft.length} in draft. Other dates, saved results and any paused routine stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Replace date'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true || busy) return;
    setState(() => busy = true);
    try {
      if (!identical(widget.j.schedule, days)) {
        throw StateError('Calendar changed');
      }
      await widget.j.scheduleDays({...days, day: widget.draft});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Updated $label')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update this date. Check the calendar and retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> update({DateTime? from, bool remove = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final now = DateTime.now();
      final target = remove
          ? null
          : await showDatePicker(
              context: context,
              firstDate: DateUtils.dateOnly(now),
              lastDate: DateTime(now.year + 2, now.month, now.day),
            );
      if (!mounted || (!remove && target == null)) return;
      final days = widget.j.schedule;
      final next = remove
          ? ({...days}..remove(from))
          : CalendarPlan.add(
              days,
              target!,
              from == null ? widget.draft : days[from]!,
              from == null ? [1, 2, 4, 8][period] : 1,
              move: from,
            );
      await widget.j.scheduleDays(next);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? 'A date is taken. Choose another start day.'
                  : 'Cannot save. Check storage or the 104-day limit.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.j.schedule;
    final progress = compareSchedule(days, widget.j.entries);
    final dates = days.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Training calendar')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Weekly repeat',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Pick the first date for a copy of your draft. Leave rest days open. Tap a session or template to copy it into the editor.',
            ),
            ModeStrip(
              const ['Once', '2 weeks', '4 weeks', '8 weeks'],
              period,
              (n) => setState(() => period = n),
            ),
            FilledButton.icon(
              onPressed: busy || widget.draft.isEmpty ? null : () => update(),
              icon: const Icon(Icons.calendar_month),
              label: Text(
                widget.draft.isEmpty ? 'Add a set first' : 'Schedule draft',
              ),
            ),
            const SizedBox(height: 20),
            Text('Templates', style: Theme.of(context).textTheme.titleLarge),
            const Text(
              'Edit sample targets and confirm equipment before training.',
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final t in CalendarPlan.templates.entries)
                  ActionChip(
                    label: Text(t.key),
                    onPressed: busy
                        ? null
                        : () => Navigator.pop(context, [
                            for (final l in t.value)
                              PlannedSet(l, l.timed ? 15 : 6),
                          ]),
                  ),
              ],
            ),
            const Divider(),
            if (dates.isNotEmpty) ...[
              const Text('Week by week · tap a date to copy its plan'),
              IgnorePointer(
                ignoring: busy,
                child: WeekPlan(progress, DateTime.now()),
              ),
              Text(
                'All scheduled dates',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
            if (dates.isEmpty) const Text('No sessions scheduled'),
            if (dates.isNotEmpty)
              const Text(
                'Estimated matches use each exercise’s saved sets in local day order. Other workouts can count. A shorter set is still logged.',
              ),
            for (final day in dates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: !busy,
                title: Text(
                  MaterialLocalizations.of(context).formatFullDate(day),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      progress[day]!.summary,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    LinearProgressIndicator(
                      value: progress[day]!.met / days[day]!.length,
                      semanticsLabel: 'Targets met',
                    ),
                    for (int i = 0; i < days[day]!.length; i++)
                      Text(progress[day]!.line(i)),
                  ],
                ),
                onTap: () => Navigator.pop(context, days[day]),
                trailing: PopupMenuButton<String>(
                  tooltip:
                      "Session options for ${MaterialLocalizations.of(context).formatFullDate(day)}",
                  enabled: !busy,
                  onSelected: (v) {
                    if (v == 'replace') {
                      replaceDay(day);
                    } else if (v == 'remaining') {
                      Navigator.pop(context, progress[day]!.unlogged);
                    } else {
                      update(from: day, remove: v == 'Remove');
                    }
                  },
                  itemBuilder: (_) => [
                    if (progress[day]!.logged > 0 &&
                        progress[day]!.unlogged.isNotEmpty)
                      const PopupMenuItem(
                        value: 'remaining',
                        child: Text('Copy unlogged sets'),
                      ),
                    if (!day.isBefore(DateUtils.dateOnly(DateTime.now())) &&
                        widget.draft.isNotEmpty &&
                        PlannedSet.encode(widget.draft) !=
                            PlannedSet.encode(days[day]!))
                      const PopupMenuItem(
                        value: 'replace',
                        child: Text('Replace with draft'),
                      ),
                    for (final v in ['Move', 'Remove'])
                      PopupMenuItem(value: v, child: Text(v)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
