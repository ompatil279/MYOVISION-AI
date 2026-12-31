import 'package:material_ui/material_ui.dart';

import '../data/routine.dart';

class SetPreview extends StatelessWidget {
  const SetPreview(this.plan, this.done, {super.key});
  final List<PlannedSet> plan;
  final List<int> done;
  @override
  Widget build(BuildContext context) {
    final next = plan[done.length];
    final prior = plan
        .take(done.length)
        .toList()
        .lastIndexWhere((s) => s.lift == next.lift);
    final changed = done.isNotEmpty && plan[done.length - 1].lift != next.lift;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Next · ${next.description}',
              style: theme.textTheme.titleMedium,
            ),
            if (prior >= 0) ...[
              const SizedBox(height: 6),
              Text(
                'Last ${next.lift.title} · ${done[prior]} / ${plan[prior].target} ${next.unit}',
              ),
            ],
            if (changed) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.videocam_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(next.lift.view)),
                ],
              ),
            ],
            if (done.length + 1 < plan.length)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Later sets (${plan.length - done.length - 1})'),
                children: [
                  for (int i = done.length + 1; i < plan.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Text('${i + 1}'),
                      title: Text(plan[i].description),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
