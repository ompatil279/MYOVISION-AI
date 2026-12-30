import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../vision/motion.dart';
import 'ask.dart';
import 'design.dart';
import 'guide.dart';
import 'live.dart';

class Lab extends StatefulWidget {
  const Lab(this.j, {super.key});
  final Journal j;
  @override
  State<Lab> createState() => _LabState();
}

class _LabState extends State<Lab> {
  late Lift lift = widget.j.entries.firstOrNull?.lift ?? Lift.squat;
  late Future<String> prior = recall(widget.j, lift);
  int drill = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movement Lab')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Practise without adding sets, records or video to your history.',
          ),
          DropdownButton<Lift>(
            isExpanded: true,
            value: lift,
            items: [
              for (final l in Lift.values)
                DropdownMenuItem(value: l, child: Text(l.title)),
            ],
            onChanged: (l) => setState(() {
              lift = l!;
              prior = recall(widget.j, lift);
            }),
          ),
          ModeStrip(
            const ['Control', 'Alignment', 'Range', 'Timing', 'Past cue'],
            drill,
            (i) => setState(() => drill = i),
          ),
          const SizedBox(height: 12),
          TrainingSurface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (drill == 4)
                  FutureBuilder<String>(
                    future: prior,
                    key: ValueKey(lift),
                    builder: (_, s) => Text(
                      s.hasError
                          ? 'History unavailable'
                          : s.data ?? 'Checking recent sets…',
                    ),
                  )
                else
                  Text(
                    [
                      'Practise a steady movement. Review the stability report.',
                      'Check your alignment and watch for side differences.',
                      'Compare comfortable movement ranges in the rep timeline.',
                      'Compare your first and last rep durations.',
                    ][drill],
                  ),
                const SizedBox(height: 14),
                MotionGuide(lift, key: ValueKey(lift)),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Live(widget.j, lift, practice: true),
              ),
            ),
            icon: const Icon(Icons.center_focus_strong),
            label: Text(lift.timed ? 'Practise 10 seconds' : 'Practise 3 reps'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    Live(widget.j, lift, practice: true, phoneTest: true),
              ),
            ),
            icon: const Icon(Icons.phonelink_setup),
            label: const Text('Phone test'),
          ),
          const Text(
            'Phone test samples battery and thermal state until Review. Keep the phone unplugged. Keep one view and count independently. Results disappear when you leave unless you export a CSV.',
          ),
          const SizedBox(height: 10),
          const Text(
            'Start when ready. You can end early. The camera uses a clear-view countdown. Review your report before leaving.',
          ),
        ],
      ),
    ),
  );
}
