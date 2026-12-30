import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';

Future<void> editDashboard(BuildContext context, Journal j) async {
  final items = j.modules.toList();
  final result = await showModalBottomSheet<List<String>>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Customize home'),
              subtitle: Text(
                'Select modules and move them up. Live coaching stays first.',
              ),
            ),
            for (final name in [
              ...items,
              ...Journal.homeModules.where((e) => !items.contains(e)),
            ])
              CheckboxListTile(
                value: items.contains(name),
                title: Text(name),
                secondary: IconButton(
                  tooltip: 'Move $name up',
                  onPressed: items.indexOf(name) > 0
                      ? () => update(() {
                          final i = items.indexOf(name);
                          items.insert(i - 1, items.removeAt(i));
                        })
                      : null,
                  icon: const Icon(Icons.arrow_upward),
                ),
                onChanged: (v) => update(() {
                  if (v == true) {
                    items.add(name);
                  } else {
                    items.remove(name);
                  }
                }),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, items),
                child: const Text('Apply layout'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (result == null) return;
  try {
    await j.saveModules(result);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save layout.')));
    }
  }
}
