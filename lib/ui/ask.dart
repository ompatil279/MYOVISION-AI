import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/gear.dart';
import '../vision/motion.dart';
import '../vision/coach.dart';

String memoryTip(Iterable<Map> reports) {
  final counts = <String, int>{};
  int usable = 0;
  for (final r in reports) {
    final coach = r['coach'];
    if (coach is! Map ||
        coach['rows'] is! List ||
        coach['variation'] != 'Standard' ||
        (coach['usable'] ?? 0) <= 0) {
      continue;
    }
    usable++;
    final tips = <String>{};
    for (final row in coach['rows']) {
      if (row is Map && row['tip'] is String && (row['count'] ?? 0) > 0) {
        tips.add(row['tip']);
      }
    }
    for (final tip in tips) {
      counts[tip] = (counts[tip] ?? 0) + 1;
    }
  }
  if (usable < 2) {
    return 'Save at least two tracked standard sets to review recurring cues.';
  }
  final top = counts.entries.where((e) => e.value >= 2).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (top.isEmpty) {
    return 'No repeated cue across $usable assessed standard sets.';
  }
  return '${top.first.key}\nFlagged in ${top.first.value} of $usable recent standard sets. Check that camera angle and load are comparable.';
}

Future<String> recall(Journal j, Lift l) async {
  final records = <Map>[];
  for (final e in j.entries.where((e) => e.lift == l).take(8)) {
    final report = await j.report(e);
    if (report != null) records.add(report);
  }
  return memoryTip(records);
}

const topics = [
  'How should I move?',
  'Where should I put my phone?',
  'Which muscles work?',
  'What equipment can I use?',
  'What should I review?',
  'What does the heatmap mean?',
];

class Ask extends StatefulWidget {
  const Ask(this.j, this.lift, {super.key});
  final Journal j;
  final Lift lift;
  @override
  State<Ask> createState() => _AskState();
}

class _AskState extends State<Ask> {
  int index = 0;
  late final memory = recall(widget.j, widget.lift);
  @override
  Widget build(BuildContext context) {
    final l = widget.lift;
    final answers = [
      '${pathTip(l)}\n${l.timed ? "Hold while tracking stays steady." : "${l.outward} → ${l.inward}."}',
      l.view,
      'Primary · ${l.primary}\nSecondary · ${l.secondary}\nThese are exercise roles. Individual recruitment can vary.',
      Gear.values
          .where((g) => g.lifts.contains(l))
          .map((g) => g.label)
          .join(' · '),
      '',
      'Estimated Muscle Activation uses movement and supported load inputs. Grey means unassessed. These colours cannot measure electrical activity, tension or force.',
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.title, style: Theme.of(context).textTheme.headlineSmall),
            const Text('Offline guide · select a question'),
            const SizedBox(height: 14),
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: index == 4
                    ? FutureBuilder<String>(
                        future: memory,
                        builder: (_, s) => Text(
                          s.hasError
                              ? 'History unavailable.'
                              : s.data ?? 'Reading local reports…',
                        ),
                      )
                    : Text(
                        answers[index],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
              ),
            ),
            for (int i = 0; i < topics.length; i++)
              ListTile(
                selected: index == i,
                title: Text(topics[i]),
                trailing: Icon(
                  index == i ? Icons.check_circle : Icons.chevron_right,
                ),
                onTap: () => setState(() => index = i),
              ),
          ],
        ),
      ),
    );
  }
}
