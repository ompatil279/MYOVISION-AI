import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/routine.dart';

class PlanLibrary extends StatefulWidget {
  const PlanLibrary(this.journal, this.draft, {super.key});
  final Journal journal;
  final List<PlannedSet> draft;
  @override
  State<PlanLibrary> createState() => _LibraryState();
}

class _LibraryState extends State<PlanLibrary> {
  final name = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> change({String? remove}) async {
    if (busy) return;
    if (remove != null) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text('Delete “$remove”?'),
          content: const Text(
            'Your draft, calendar and history will stay unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (remove == null) {
        await widget.journal.storePlan(name.text, widget.draft);
        name.clear();
      } else {
        await widget.journal.deletePlan(remove);
      }
    } on ArgumentError {
      error = 'Choose a new, nonempty name.';
    } catch (_) {
      error = 'Could not update saved routines. Try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final plans = widget.journal.plans;
    final titles = plans.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved routines')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (draft.isNotEmpty) ...[
              TextField(
                controller: name,
                enabled: !busy,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'Routine name',
                  hintText: 'Upper body A',
                ),
              ),
              FilledButton.icon(
                onPressed: busy ? null : () => change(),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Save draft as a copy'),
              ),
            ] else
              const Text('Add sets in My routine to save a new copy.'),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 20),
            Text(
              'On this phone · ${titles.length}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final title in titles)
              Card(
                key: ValueKey(title),
                child: ExpansionTile(
                  title: Text(title),
                  subtitle: Text(
                    '${plans[title]!.length} ${plans[title]!.length == 1 ? "set" : "sets"} · ${plans[title]!.first.lift.title} first',
                  ),
                  childrenPadding: const EdgeInsets.all(12),
                  children: [
                    for (final step in plans[title]!)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          [
                            step.description,
                            if (step.restAfter != null)
                              '${step.restAfter} s rest preset',
                          ].join(' · '),
                        ),
                      ),
                    const Divider(),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: busy
                              ? null
                              : () => Navigator.pop(context, plans[title]),
                          child: Text(
                            draft.isEmpty ? 'Load routine' : 'Replace draft',
                          ),
                        ),
                        if (draft.isNotEmpty)
                          OutlinedButton(
                            onPressed:
                                busy ||
                                    draft.length + plans[title]!.length >
                                        PlannedSet.limit
                                ? null
                                : () => Navigator.pop(context, [
                                    ...draft,
                                    ...plans[title]!,
                                  ]),
                            child: const Text('Append sets'),
                          ),
                        IconButton(
                          tooltip: 'Delete $title',
                          onPressed: busy ? null : () => change(remove: title),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
