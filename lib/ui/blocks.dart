import 'package:material_ui/material_ui.dart';

import '../data/blocks.dart';
import '../data/journal.dart';
import '../data/local_log.dart';
import '../vision/motion.dart';
import 'design.dart';
import 'live.dart';
import 'planner.dart';

class Blocks extends StatefulWidget {
  const Blocks(this.j, {super.key});
  final Journal j;
  @override
  State<Blocks> createState() => _BlocksState();
}

class _BlocksState extends State<Blocks> {
  Journal get j => widget.j;
  List<Map<String, dynamic>> saved = [];
  bool busy = true;
  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final prior = await j.readBook(Book.programs);
    for (final s in prior.where(
      (s) =>
          s['run'] != null &&
          (s['steps'] as List).any((v) => v['done'] == null),
    )) {
      await reconcile(j, s);
    }
    final rows = await j.readBook(Book.programs);
    if (mounted) {
      setState(() {
        saved = rows;
        busy = false;
      });
    }
  }

  Future<void> buildSession() async {
    if (j.routine.isEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => Planner(j)),
      );
      if (j.routine.isEmpty || !mounted) return;
    }
    final steps = [
      for (final p in j.routine)
        BlockStep(p.lift, p.target, SetRole.work, null, p.restAfter),
    ];
    String name = '', session = '';
    DateTime date = DateUtils.dateOnly(DateTime.now());
    final yes = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            0,
            18,
            24 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          children: [
            Text(
              'Schedule routine',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            TextField(
              decoration: const InputDecoration(labelText: 'Training block'),
              maxLength: 48,
              onChanged: (s) => change(() => name = s.trim()),
            ),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Session name · e.g. AM or PM',
              ),
              maxLength: 48,
              onChanged: (s) => change(() => session = s.trim()),
            ),
            TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (ctx.mounted && d != null) change(() => date = d);
              },
              child: Text(date.toString().split(' ').first),
            ),
            const Text(
              'Expand a set to adjust its exercise, role, target or planned external kg. Verify actual load after training.',
            ),
            for (int i = 0; i < steps.length; i++) editor(steps[i], i, change),
            FilledButton(
              onPressed:
                  name.isEmpty ||
                      session.isEmpty ||
                      steps.any(
                        (s) =>
                            s.target < 1 ||
                            s.target > 999 ||
                            s.kg != null && (!s.kg!.isFinite || s.kg! < 0),
                      )
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Add to block'),
            ),
          ],
        ),
      ),
    );
    if (yes != true) return;
    await j.amend(
      Book.programs,
      (items) => items.insert(0, {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'block': name,
        'session': session,
        'date': date.toIso8601String(),
        'steps': [for (final s in steps) s.encode()],
      }),
    );
    await reload();
  }

  Widget editor(BlockStep s, int i, StateSetter change) {
    final suggestion = propose(s, comparableHistory(saved, s));
    return ExpansionTile(
      title: Text('${i + 1} · ${s.plan.description}'),
      subtitle: Text(s.role.label),
      children: [
        DropdownButton<Lift>(
          isExpanded: true,
          value: s.lift,
          items: [
            for (final l in Lift.values)
              if (l.timed == s.lift.timed)
                DropdownMenuItem(value: l, child: Text(l.title)),
          ],
          onChanged: (l) => change(() {
            s.lift = l!;
          }),
        ),
        ModeStrip(
          SetRole.values.map((e) => e.label).toList(),
          s.role.index,
          (v) => change(() => s.role = SetRole.values[v]),
        ),
        TextFormField(
          key: ValueKey('${s.lift.name}-$i'),
          initialValue: s.target.toString(),
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: 'Target ${s.plan.unit}'),
          onChanged: (v) => change(() => s.target = int.tryParse(v) ?? 0),
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Planned kg · optional'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) =>
              change(() => s.kg = v.isEmpty ? null : num.tryParse(v) ?? -1),
        ),
        if (suggestion != null)
          ListTile(
            title: Text('Suggested · ${suggestion.target} ${s.plan.unit}'),
            subtitle: Text(
              '${suggestion.reason} Edit the target above to apply.',
            ),
          ),
      ],
    );
  }

  Future<void> log(Map session, int i) async {
    final row = session['steps'][i];
    int? n = row['done'], effort = row['effort'];
    num? kg = row['actualKg'];
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          scrollable: true,
          title: Text(BlockStep.decode(row).plan.description),
          content: Column(
            children: [
              TextFormField(
                initialValue: n?.toString(),
                enabled: row['source'] != 'Camera',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Completed'),
                onChanged: (v) => change(() => n = int.tryParse(v)),
              ),
              TextFormField(
                initialValue: kg?.toString(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Confirm external kg · 0 for none',
                ),
                onChanged: (v) => change(() => kg = num.tryParse(v)),
              ),
              TextFormField(
                initialValue: effort?.toString(),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Self-rated effort 1–10',
                ),
                onChanged: (v) => change(() => effort = int.tryParse(v)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  n == null ||
                      n! < 0 ||
                      n! > 9999 ||
                      kg == null ||
                      !kg!.isFinite ||
                      kg! < 0 ||
                      effort == null ||
                      effort! < 1 ||
                      effort! > 10
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    if (yes != true) return;
    await updateSession(j, session['id'], (s) {
      final r = s['steps'][i];
      r['done'] = n;
      r['effort'] = effort;
      r['actualKg'] = kg;
      r['source'] ??= 'Manual';
      s['logged'] = DateTime.now().millisecondsSinceEpoch;
    });
    await reload();
  }

  Future<void> launch(Map session) async {
    if (busy || j.pending != null) return;
    setState(() => busy = true);
    final plan = [for (final m in session['steps']) BlockStep.decode(m).plan];
    await j.startRoutine(plan);
    final c = j.pending!;
    await updateSession(j, session['id'], (s) {
      s['run'] = c.id;
      s['started'] = DateTime.now().millisecondsSinceEpoch;
    });
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Live(j, c.next.lift, plan: plan, checkpoint: c),
      ),
    );
    await reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Training blocks')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TrainingSurface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Plan your training',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Build a routine or circuit, then schedule copies in named blocks. Log manually or match camera sets by routine ID.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: busy ? null : buildSession,
                  child: Text(
                    j.routine.isEmpty
                        ? 'Build first routine'
                        : 'Schedule current routine',
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => Planner(j)),
                    );
                    if (mounted) reload();
                  },
                  child: const Text(
                    'Edit routine & circuits',
                    style: TextStyle(color: aqua),
                  ),
                ),
              ],
            ),
            featured: true,
          ),
          if (j.pending != null)
            const Text(
              'Resume the active routine from Home before launching another.',
            ),
          if (busy) const LinearProgressIndicator(),
          for (final name in saved.map((s) => s['block']).toSet()) ...[
            Text(name, style: Theme.of(context).textTheme.titleLarge),
            for (final s in saved.where((s) => s['block'] == name))
              sessionCard(s),
          ],
        ],
      ),
    ),
  );
  Widget sessionCard(Map s) {
    final steps = s['steps'] as List;
    final n = steps.where((r) => r['done'] != null).length;
    return Card(
      child: ExpansionTile(
        title: Text('${s["session"]} · ${s["date"].split("T").first}'),
        subtitle: Text('$n / ${steps.length} logged'),
        children: [
          for (int i = 0; i < steps.length; i++)
            ListTile(
              title: Text(
                '${BlockStep.decode(steps[i]).role.label} · ${BlockStep.decode(steps[i]).plan.description}',
              ),
              subtitle: Text(
                'Planned ${steps[i]["kg"] ?? "—"} kg · ${steps[i]["source"] ?? "Unlogged"} ${steps[i]["done"] ?? "—"}\nActual ${steps[i]["actualKg"] ?? "—"} kg · effort ${steps[i]["effort"] ?? "—"}',
              ),
              onTap: () => log(s, i),
            ),
          if (n == 0 && s['run'] == null)
            FilledButton(
              onPressed: busy || j.pending != null ? null : () => launch(s),
              child: const Text('Launch camera routine'),
            ),
        ],
      ),
    );
  }
}
