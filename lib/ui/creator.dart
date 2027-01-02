import 'package:material_ui/material_ui.dart';

import '../data/local_log.dart';
import '../data/journal.dart';
import '../vision/custom.dart';
import '../vision/kinematics.dart';
import 'design.dart';
import 'live.dart';

class Creator extends StatefulWidget {
  const Creator(this.j, {super.key});
  final Journal j;
  @override
  State<Creator> createState() => _CreatorState();
}

class _CreatorState extends State<Creator> {
  late Future<List<Map<String, dynamic>>> book = widget.j.readBook(
    Book.definitions,
  );
  void reload() => setState(() => book = widget.j.readBook(Book.definitions));
  Future<void> edit(Definition? seed, {String? key}) async {
    final d =
        seed ??
        const Definition(
          '',
          '',
          '',
          '',
          AxisJoint.elbow,
          0,
          150,
          80,
          false,
          '',
        );
    final fields = [d.name, d.gear, d.target, d.category, d.notes];
    var side = d.side,
        axis = d.axis,
        hold = d.hold,
        start = d.start,
        end = d.end;
    final def = await showModalBottomSheet<Definition>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, rebuild) {
          final model = Definition(
            fields[0].trim(),
            fields[1].trim(),
            fields[2].trim(),
            fields[3].trim(),
            axis,
            side,
            start,
            end,
            hold,
            fields[4],
          );
          return ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              30 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            children: [
              Text(
                'Exercise definition',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              for (int i = 0; i < fields.length; i++)
                TextFormField(
                  initialValue: fields[i],
                  maxLength: i == 4 ? 400 : 64,
                  decoration: InputDecoration(
                    labelText: [
                      'Exercise name',
                      'Equipment',
                      'Target muscles',
                      'Movement category',
                      'Technique notes',
                    ][i],
                  ),
                  onChanged: (s) => rebuild(() => fields[i] = s),
                ),
              DropdownButton<AxisJoint>(
                value: axis,
                items: [
                  for (final a in AxisJoint.values)
                    DropdownMenuItem(value: a, child: Text(a.title)),
                ],
                onChanged: (v) => rebuild(() => axis = v!),
              ),
              ModeStrip(
                const ['Left', 'Right'],
                side,
                (v) => rebuild(() => side = v),
              ),
              SwitchListTile(
                title: const Text('Timed hold at end angle'),
                value: hold,
                onChanged: (v) => rebuild(() => hold = v),
              ),
              for (final first in [true, false]) ...[
                Text('${first ? "Start" : "End"} · ${first ? start : end}°'),
                Slider(
                  value: (first ? start : end).toDouble(),
                  min: 0,
                  max: 180,
                  divisions: 180,
                  onChanged: (v) => rebuild(() {
                    if (first) {
                      start = v.round();
                    } else {
                      end = v.round();
                    }
                  }),
                ),
              ],
              const Text(
                'Experimental single-joint targets. Choose comfortable endpoints at least 20° apart. No automatic exercise recognition.',
              ),
              FilledButton(
                onPressed: model.valid ? () => Navigator.pop(ctx, model) : null,
                child: const Text('Save definition'),
              ),
            ],
          );
        },
      ),
    );
    if (def == null) return;
    await widget.j.amend(Book.definitions, (items) {
      items.removeWhere((m) => m['id'] == key);
      items.insert(0, {
        ...def.encode(),
        'id': key ?? DateTime.now().microsecondsSinceEpoch.toString(),
      });
    });
    if (mounted) reload();
  }

  Future<void> record(Map item, bool manual) async {
    final d = Definition.read(item);
    final result = manual
        ? null
        : await Navigator.push<AngleTrial>(
            context,
            MaterialPageRoute(
              builder: (_) => Live(widget.j, null, custom: AngleTrial(d)),
            ),
          );
    if (!mounted || (!manual && result == null)) return;
    int n = result?.result ?? 0;
    bool reference = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          scrollable: true,
          title: Text(d.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (result != null)
                Text(
                  'Experimental estimate · ${result.result} ${d.hold ? "s" : "reps"}',
                ),
              TextFormField(
                initialValue: n.toString(),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: d.hold
                      ? 'Confirmed seconds'
                      : 'Confirmed repetitions',
                ),
                onChanged: (v) => change(() => n = int.tryParse(v) ?? 0),
              ),
              if (result != null && result.samples.length >= 3)
                CheckboxListTile(
                  title: const Text('Keep local angle reference'),
                  subtitle: const Text('Up to 300 samples. No images.'),
                  value: reference,
                  onChanged: (v) => change(() => reference = v!),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: n > 0 && n <= 9999
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Log set'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final values = result?.samples.map((p) => p[1]).toList() ?? [];
    values.sort();
    await widget.j.amend(Book.definitions, (items) {
      final i = items.firstWhere((r) => r['id'] == item['id']);
      final log = (i['log'] ??= []) as List;
      log.insert(0, {
        'time': DateTime.now().toIso8601String(),
        'result': n,
        'manual': manual,
      });
      if (reference) {
        i['reference'] = result!.samples;
        i['range'] = '${values.first}° – ${values.last}°';
      }
    });
    if (mounted) reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exercise Creator')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TrainingSurface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Build your movement',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Text(
                  'Built-in recognition stays in Camera Coach. Here, preview one joint or log manually. Custom counts stay separate from automatic records.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => edit(null),
                  icon: const Icon(Icons.add),
                  label: const Text('Create exercise'),
                ),
              ],
            ),
            featured: true,
          ),
          const Text('Experimental templates'),
          Wrap(
            spacing: 8,
            children: [
              for (final d in Definition.seeds)
                ActionChip(label: Text(d.name), onPressed: () => edit(d)),
            ],
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: book,
            builder: (_, s) {
              if (s.hasError) {
                return TextButton(
                  onPressed: reload,
                  child: const Text('Retry loading definitions'),
                );
              }
              return Column(
                children: [
                  for (final item in s.data ?? <Map<String, dynamic>>[])
                    card(item),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
  Widget card(Map item) {
    final d = Definition.read(item);
    return Card(
      child: ExpansionTile(
        title: Text(d.name),
        subtitle: Text('${d.gear} · ${d.axis.title} · ${d.start}° → ${d.end}°'),
        children: [
          Text('${d.category} · ${d.target}\n${d.notes}'),
          if (item['range'] != null)
            Text('Recorded reference · ${item["range"]}'),
          FilledButton(
            onPressed: () => record(item, false),
            child: const Text('Preview & calibrate'),
          ),
          TextButton(
            onPressed: () => record(item, true),
            child: const Text('Manual log'),
          ),
          TextButton(
            onPressed: () => edit(d),
            child: const Text('Edit as new exercise'),
          ),
          for (final row in (item['log'] ?? []) as List)
            Text(
              '${row["time"].substring(0, 10)} · ${row["result"]} ${d.hold ? "s" : "reps"} · ${row["manual"] ? "Manual" : "Confirmed"}',
            ),
          TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete this definition and its logs?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await widget.j.amend(
                  Book.definitions,
                  (rows) => rows.removeWhere((r) => r['id'] == item['id']),
                );
                if (mounted) reload();
              }
            },
            child: const Text('Delete exercise'),
          ),
        ],
      ),
    );
  }
}
