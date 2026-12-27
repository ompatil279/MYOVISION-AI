import 'package:material_ui/material_ui.dart';

import '../data/adaptive.dart';
import '../data/journal.dart';
import '../vision/loading.dart';

class SuggestSheet extends StatefulWidget {
  const SuggestSheet(this.j, {super.key});
  final Journal j;
  @override
  State<SuggestSheet> createState() => _SuggestSheetState();
}

class _SuggestSheetState extends State<SuggestSheet> {
  late final history = recentSets(widget.j, DateTime.now());
  FocusArea focus = FocusArea.balanced;
  CheckIn check = CheckIn.usual;
  late bool pair = widget.j.setup == Setup.pair;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Plan for today',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const Text(
            'How do you feel about training today? This choice stays in this sheet.',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final c in CheckIn.values)
                ChoiceChip(
                  label: Text(switch (c) {
                    CheckIn.usual => 'As usual',
                    CheckIn.lighter => 'Lighter',
                    CheckIn.rest => 'Rest today',
                  }),
                  selected: check == c,
                  onSelected: (_) => setState(() => check = c),
                ),
            ],
          ),
          if (check == CheckIn.rest)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close without changes'),
            )
          else ...[
            const Divider(),
            Wrap(
              spacing: 8,
              children: [
                for (final f in FocusArea.values)
                  ChoiceChip(
                    label: Text(switch (f) {
                      FocusArea.balanced => 'Mixed',
                      FocusArea.upper => 'Upper body',
                      FocusArea.lower => 'Lower body',
                    }),
                    selected: f == focus,
                    onSelected: (_) => setState(() => focus = f),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Two equal dumbbells'),
              subtitle: Text(pair ? 'Paired weights' : 'Body weight only'),
              value: pair,
              onChanged: (v) => setState(() => pair = v),
            ),
            FutureBuilder<List<Observation>>(
              future: history,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                final kg = widget.j.setup == Setup.pair
                    ? widget.j.resistance
                    : null;
                final draft = suggest(
                  focus,
                  pair ? Setup.pair : Setup.body,
                  check,
                  s.data ?? [],
                  kg,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (s.hasError)
                      const Text('History unavailable. Using starter targets.'),
                    if (pair)
                      Text(
                        kg == null || kg <= 0
                            ? 'No paired load set. Using starter targets.'
                            : 'Matching combined load of $kg kg',
                      ),
                    for (final item in draft)
                      Card(
                        child: ListTile(
                          title: Text(item.step.description),
                          subtitle: Text(item.reason),
                        ),
                      ),
                    const Text(
                      'Uses standard sets with matching equipment from the latest 60 sets within 6 weeks. Review each suggestion. Confirm resistance in the camera before starting.',
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(
                        context,
                        draft.map((v) => v.step).toList(),
                      ),
                      child: const Text('Replace draft'),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    ),
  );
}
