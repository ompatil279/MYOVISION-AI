import 'circuit.dart';
import 'plan_library.dart';
import 'calendar.dart';
import 'suggest.dart';

import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/routine.dart';
import '../vision/motion.dart';
import 'live.dart';

class Planner extends StatefulWidget {
  const Planner(this.journal, {this.initial, super.key});
  final List<PlannedSet>? initial;
  final Journal journal;
  @override
  State<Planner> createState() => _PlannerState();
}

class _PlannerState extends State<Planner> {
  late final steps = (widget.initial ?? widget.journal.routine).toList();
  bool saving = false;
  bool get changed =>
      PlannedSet.encode(steps) != PlannedSet.encode(widget.journal.routine);
  Future<void> copyDay() async {
    final days = trainingDays(widget.journal.entries);
    final picked = await showModalBottomSheet<List<PlannedSet>>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Repeat a training day'),
              subtitle: Text(
                'Copy positive counts and holds in order. Review the targets before saving. The draft replaces the current list.',
              ),
            ),
            if (days.isEmpty)
              const ListTile(title: Text('No eligible sets yet')),
            for (final day in days.entries)
              ListTile(
                enabled: day.value.length <= PlannedSet.limit,
                title: Text(
                  MaterialLocalizations.of(ctx).formatMediumDate(day.key),
                ),
                subtitle: Text(
                  day.value.length > PlannedSet.limit
                      ? 'More than 60 sets'
                      : '${day.value.length} sets · ${day.value.first.lift.title} first',
                ),
                onTap: () => Navigator.pop(ctx, day.value),
              ),
          ],
        ),
      ),
    );
    replaceDraft(picked);
  }

  void replaceDraft(List<PlannedSet>? picked) {
    if (picked == null || !mounted) return;
    final old = steps.toList();
    setState(() {
      steps
        ..clear()
        ..addAll(picked);
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Copied into draft'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (mounted &&
                  !saving &&
                  PlannedSet.encode(steps) == PlannedSet.encode(picked)) {
                setState(() {
                  steps
                    ..clear()
                    ..addAll(old);
                });
              }
            },
          ),
        ),
      );
  }

  Future<void> edit([int? index]) async {
    final old = index == null ? null : steps[index];
    final step = await showModalBottomSheet<PlannedSet>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Editor(old),
    );
    if (!mounted || step == null) return;
    setState(() {
      if (index == null) {
        steps.add(step);
      } else {
        steps[index] = step;
      }
    });
  }

  Future<void> save({bool launch = false}) async {
    if (saving) return;
    if (launch && widget.journal.pending != null) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Start a new routine?'),
          content: const Text(
            'This replaces the paused routine. Completed sets stay in history.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start new'),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    setState(() => saving = true);
    try {
      await widget.journal.saveRoutine(steps);
      if (launch) await widget.journal.startRoutine(steps);
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save. Your edits are still here.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (!launch) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Routine saved on this phone.')),
      );
      return;
    }
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => Live(
          widget.journal,
          steps.first.lift,
          plan: List.unmodifiable(steps),
          checkpoint: widget.journal.pending,
        ),
      ),
    );
    if (mounted && done == true) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final full = steps.length >= PlannedSet.limit;
    return PopScope(
      canPop: !saving && !changed,
      onPopInvokedWithResult: (popped, _) async {
        if (popped || saving) return;
        final discard = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Discard routine edits?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My routine'),
          actions: [
            IconButton(
              tooltip: 'Training calendar',
              icon: const Icon(Icons.calendar_month),
              onPressed: saving
                  ? null
                  : () async => replaceDraft(
                      await Navigator.push<List<PlannedSet>>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProgramCalendar(widget.journal, steps),
                        ),
                      ),
                    ),
            ),
            TextButton(
              onPressed: changed && !saving ? () => save() : null,
              child: const Text('Save'),
            ),
          ],
        ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: saving,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        '${steps.length} planned ${steps.length == 1 ? "set" : "sets"}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Text(
                        'Each target saves a set automatically. You can save early. Check resistance and camera position before each exercise.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Suggest a routine'),
                        onPressed: () async => replaceDraft(
                          await showModalBottomSheet<List<PlannedSet>>(
                            context: context,
                            useSafeArea: true,
                            isScrollControlled: true,
                            builder: (_) => SuggestSheet(widget.journal),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.bookmarks_outlined),
                        label: const Text('Saved routines'),
                        onPressed: () async => replaceDraft(
                          await Navigator.push<List<PlannedSet>>(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  PlanLibrary(widget.journal, steps),
                            ),
                          ),
                        ),
                      ),
                      if (widget.journal.entries.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: copyDay,
                          icon: const Icon(Icons.history),
                          label: const Text('Repeat a training day'),
                        ),
                      for (int i = 0; i < steps.length; i++)
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(child: Text('${i + 1}')),
                            title: Text(steps[i].description),
                            subtitle: Text(
                              [
                                steps[i].lift.view,
                                if (steps[i].restAfter != null &&
                                    i < steps.length - 1)
                                  'Then rest ${steps[i].restAfter} s',
                              ].join('\n'),
                            ),
                            onTap: () => edit(i),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Set ${i + 1} actions',
                              onSelected: (action) async {
                                if (action == 'circuit') {
                                  replaceDraft(
                                    await showModalBottomSheet<
                                      List<PlannedSet>
                                    >(
                                      context: context,
                                      isScrollControlled: true,
                                      useSafeArea: true,
                                      builder: (_) => CircuitSheet(steps, i),
                                    ),
                                  );
                                  return;
                                }
                                setState(() {
                                  switch (action) {
                                    case 'copy':
                                      steps.insert(i + 1, steps[i]);
                                    case 'up':
                                      steps.insert(i - 1, steps.removeAt(i));
                                    case 'down':
                                      steps.insert(i + 1, steps.removeAt(i));
                                    case 'remove':
                                      steps.removeAt(i);
                                  }
                                });
                              },
                              itemBuilder: (_) => [
                                if (!full)
                                  const PopupMenuItem(
                                    value: 'circuit',
                                    child: Text('Build a circuit'),
                                  ),
                                if (!full)
                                  const PopupMenuItem(
                                    value: 'copy',
                                    child: Text('Duplicate'),
                                  ),
                                if (i > 0)
                                  const PopupMenuItem(
                                    value: 'up',
                                    child: Text('Move up'),
                                  ),
                                if (i < steps.length - 1)
                                  const PopupMenuItem(
                                    value: 'down',
                                    child: Text('Move down'),
                                  ),
                                const PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Remove'),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: full ? null : () => edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add set'),
                      ),
                      FilledButton(
                        onPressed: steps.isEmpty || saving
                            ? null
                            : () => save(launch: true),
                        child: Text(saving ? 'Saving…' : 'Start routine'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.old);
  final PlannedSet? old;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late int? restAfter = widget.old?.restAfter;
  late Lift lift = widget.old?.lift ?? Lift.squat;
  late final input = TextEditingController(
    text: widget.old?.target.toString() ?? '',
  );
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(input.text.trim());
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButton<Lift>(
              isExpanded: true,
              value: lift,
              items: [
                for (final l in Lift.values)
                  DropdownMenuItem(value: l, child: Text(l.title)),
              ],
              onChanged: (l) => setState(() {
                if (l != null) {
                  if (l.timed != lift.timed) input.clear();
                  lift = l;
                }
              }),
            ),
            Text(lift.view),
            const SizedBox(height: 14),
            TextField(
              controller: input,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: lift.timed ? 'Hold seconds' : 'Full reps',
                helperText: 'Enter your own target from 1 to 999',
              ),
            ),
            DropdownButtonFormField<int>(
              initialValue: restAfter ?? 0,
              isExpanded: true,
              itemHeight: null,
              decoration: const InputDecoration(
                labelText: 'Rest before the next set',
              ),
              items: [
                const DropdownMenuItem(
                  value: 0,
                  child: Text('Workout default'),
                ),
                for (final n in PlannedSet.rests)
                  DropdownMenuItem(value: n, child: Text('$n seconds')),
              ],
              onChanged: (n) => setState(() => restAfter = n == 0 ? null : n),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: value == null || value < 1 || value > 999
                  ? null
                  : () => Navigator.pop(
                      context,
                      PlannedSet(lift, value, restAfter: restAfter),
                    ),
              child: const Text('Confirm set'),
            ),
          ],
        ),
      ),
    );
  }
}

Map<DateTime, List<PlannedSet>> trainingDays(Iterable<Entry> rows) {
  final result = <DateTime, List<PlannedSet>>{};
  final sorted = rows.toList()..sort((a, b) => a.time.compareTo(b.time));
  for (final e in sorted) {
    final t = e.time.toLocal();
    final value = e.lift.timed ? e.seconds : e.reps;
    if (value < 1 || value > 999) continue;
    (result[DateTime(t.year, t.month, t.day)] ??= []).add(
      PlannedSet(e.lift, value),
    );
  }
  return {for (final d in result.keys.toList().reversed) d: result[d]!};
}
