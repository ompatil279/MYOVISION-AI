import 'package:material_ui/material_ui.dart';

import '../data/routine.dart';
import 'design.dart';

List<PlannedSet> expandCircuit(
  List<PlannedSet> plan,
  int first,
  int last,
  int rounds,
  int? rest,
) {
  if (first < 0 ||
      last < first ||
      last >= plan.length ||
      rounds < 2 ||
      rounds > 6 ||
      plan.length + (last - first + 1) * (rounds - 1) > PlannedSet.limit ||
      (rest != null && !PlannedSet.rests.contains(rest))) {
    throw ArgumentError('Invalid circuit');
  }
  return [
    ...plan.take(first),
    for (int r = 1; r <= rounds; r++) ...[
      ...plan.getRange(first, last),
      if (r == rounds || rest == null)
        plan[last]
      else
        PlannedSet(plan[last].lift, plan[last].target, restAfter: rest),
    ],
    ...plan.skip(last + 1),
  ];
}

class CircuitSheet extends StatefulWidget {
  const CircuitSheet(this.plan, this.first, {super.key});
  final List<PlannedSet> plan;
  final int first;
  @override
  State<CircuitSheet> createState() => _CircuitState();
}

class _CircuitState extends State<CircuitSheet> {
  late int last = widget.plan.length - 1;
  int rounds = 2, rest = 0;
  @override
  Widget build(BuildContext context) {
    final plan = widget.plan, first = widget.first;
    final count = plan.length + (last - first + 1) * (rounds - 1);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Build a circuit',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text('Start at set ${first + 1} · ${plan[first].description}'),
            DropdownButton<int>(
              isExpanded: true,
              value: last,
              items: [
                for (int i = first; i < plan.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      'Through ${i + 1} · ${plan[i].lift.title}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (i) => setState(() => last = i!),
            ),
            const Text('Total rounds including the original'),
            ModeStrip(
              const ['2', '3', '4', '5', '6'],
              rounds - 2,
              (i) => setState(() => rounds = i + 2),
            ),
            const SizedBox(height: 16),
            const Text('Rest between rounds'),
            ModeStrip(
              ['Keep preset', for (final n in PlannedSet.rests) '${n}s'],
              rest,
              (i) => setState(() => rest = i),
            ),
            const SizedBox(height: 12),
            Text(
              'Each round · ${plan.getRange(first, last + 1).map((s) => s.lift.title).join(" → ")}',
            ),
            Text(
              count > PlannedSet.limit
                  ? '$count sets exceeds the 60-set limit. Shorten the block or use fewer rounds.'
                  : '$count sets in the routine. The final round keeps its original rest.',
            ),
            FilledButton(
              onPressed: count > PlannedSet.limit
                  ? null
                  : () => Navigator.pop(
                      context,
                      expandCircuit(
                        plan,
                        first,
                        last,
                        rounds,
                        rest == 0 ? null : PlannedSet.rests[rest - 1],
                      ),
                    ),
              child: const Text('Apply circuit'),
            ),
          ],
        ),
      ),
    );
  }
}
