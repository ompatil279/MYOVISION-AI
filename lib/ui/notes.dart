import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';

Future<void> editNote(BuildContext context, Journal j, Entry e) async {
  try {
    final report = await j.report(e);
    if (!context.mounted) return;
    if (report == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No report for this set.')));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Notes(j, e, report),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open the set.')));
    }
  }
}

class _Notes extends StatefulWidget {
  const _Notes(this.j, this.e, this.report);
  final Journal j;
  final Entry e;
  final Map<String, dynamic> report;
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  late String note = widget.report['note'] ?? '';
  late int? effort = widget.report['effort'];
  bool busy = false, failed = false;
  Future<void> save() async {
    setState(() => busy = true);
    try {
      await widget.j.annotate(widget.e, note, effort);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.e.lift.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text('How hard did the set feel? Select again to clear.'),
          Wrap(
            spacing: 6,
            children: [
              for (int i = 1; i <= 10; i++)
                ChoiceChip(
                  label: Text('$i'),
                  selected: effort == i,
                  onSelected: busy
                      ? null
                      : (v) => setState(() => effort = v ? i : null),
                ),
            ],
          ),
          const Text('1 · Very easy                10 · Maximum effort'),
          const SizedBox(height: 14),
          TextFormField(
            enabled: !busy,
            initialValue: note,
            onChanged: (s) => note = s,
            maxLines: 4,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Private set note',
              hintText: 'Equipment, variation or technique reminder',
            ),
          ),
          const Text(
            'Saved with this report. Excluded from CSV and cloud totals.',
          ),
          if (failed) const Text('Save failed. Try again.'),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Saving…' : 'Save feedback'),
          ),
        ],
      ),
    ),
  );
}
