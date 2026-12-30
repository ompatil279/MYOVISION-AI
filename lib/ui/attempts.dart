import 'package:material_ui/material_ui.dart';

import '../vision/twin.dart';
import 'body.dart';

class Attempts extends StatefulWidget {
  const Attempts(this.data, {super.key});
  final Map data;
  @override
  State<Attempts> createState() => _AttemptsState();
}

class _AttemptsState extends State<Attempts> {
  int selected = 0;
  String seconds(num n) => '${(n / 1000).toStringAsFixed(2)} s';
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data['eventVersion'] != 1) return const SizedBox.shrink();
    final rows = (data['events'] as List).cast<Map>();
    if (rows.isEmpty) return const SizedBox.shrink();
    final index = selected.clamp(0, rows.length - 1);
    final row = rows[index];
    final full = rows.where((r) => r['full'] == true).toList();
    final maxMs = rows
        .map((r) => r['ms'] as int)
        .reduce((a, b) => a > b ? a : b);
    final key = row['rep']?.toString();
    final tape = data['heat'];
    final clip = key == null ? null : tape?['clips']?[key];
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rep timeline', style: Theme.of(context).textTheme.titleLarge),
            const Text(
              'Select an attempt. Bar height shows duration within this set.',
            ),
            SizedBox(
              height: 94,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final r = rows[i];
                  final label = r['full'] == true ? 'R${r["rep"]}' : 'Part';
                  return Semantics(
                    selected: index == i,
                    label: 'Attempt ${i + 1}, ${seconds(r["ms"])}',
                    child: InkWell(
                      onTap: () => setState(() => selected = i),
                      child: SizedBox(
                        width: 60,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 24,
                              height: 46 * r['ms'] / maxMs,
                              decoration: BoxDecoration(
                                color: index == i
                                    ? scheme.primary
                                    : scheme.outline,
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            FittedBox(child: Text(label)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(),
            Text(
              'Attempt ${index + 1} · ${row["full"] ? "Full" : "Partial"} · ${seconds(row["ms"])}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${row["variation"]} · ${row["side"] == 0 ? "Left" : "Right"} · minimum landmark quality ${(100 * row["quality"]).round()}%',
            ),
            if (row['tracked'] == true)
              Text(
                'Range ${row["range"].round()}° · ${row["min"].round()}° to ${row["max"].round()}°',
              )
            else
              const Text('Limited tracking · range unavailable'),
            if (row['conMs'] != null)
              Text(
                'Estimated concentric ${seconds(row["conMs"])} · eccentric ${seconds(row["eccMs"])}\nSplit at the furthest angle. Pauses included.',
              ),
            for (final cue in row['cues'])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: Text(cue),
              ),
            if (clip != null)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HeatReplay({
                      ...tape as Map,
                      'clips': {key: clip},
                    }, twin: Twin.read(data['twin'] ?? {})),
                  ),
                ),
                child: const Text('Replay this rep'),
              ),
            if (full.length >= 2) ...[
              const Divider(),
              Text(
                'First → last full · ${seconds(full.first["ms"])} → ${seconds(full.last["ms"])}',
              ),
              if (full.first['side'] == full.last['side'] &&
                  full.first['range'] != null &&
                  full.last['range'] != null)
                Text(
                  'Range · ${full.first["range"].round()}° → ${full.last["range"].round()}°',
                ),
            ],
          ],
        ),
      ),
    );
  }
}
