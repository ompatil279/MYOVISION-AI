import '../data/pace_history.dart';
import 'pace_card.dart';
import '../vision/tempo.dart';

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
  Future<List<PaceSet>>? history;
  void selectDrill(int value) {
    setState(() {
      drill = value;
      if (value == 3 && !lift.timed) history ??= paceHistory(widget.j, lift);
    });
  }

  int drill = 0, pace = 3, lowering = 0;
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
              history = drill == 3 && !lift.timed
                  ? paceHistory(widget.j, lift)
                  : null;
              pace = 3;
              lowering = 0;
            }),
          ),
          ModeStrip(
            const ['Control', 'Alignment', 'Range', 'Timing', 'Past cue'],
            drill,
            selectDrill,
          ),
          const SizedBox(height: 12),
          if (drill == 3 && !lift.timed) ...[
            const Text('Seconds per full rep · includes pauses'),
            ModeStrip(
              [for (final t in tempos.skip(1)) '${t}s'],
              pace - 2,
              (i) => setState(() {
                pace = i + 2;
                if (lowering >= pace) lowering = 0;
              }),
            ),
            const Text('Lowering within each rep · optional'),
            ModeStrip(
              ['Off', for (int i = 1; i < pace; i++) '${i}s down'],
              lowering,
              (i) => setState(() => lowering = i),
            ),
            FutureBuilder<List<PaceSet>>(
              key: ValueKey(lift),
              future: history,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'History unavailable. Set your timing manually.',
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                return PaceCard(snapshot.requireData, (n) {
                  pulse(context);
                  setState(() {
                    pace = n;
                    lowering = 0;
                  });
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          'Practice set to $n s per rep. Lowering target cleared.',
                        ),
                      ),
                    );
                });
              },
            ),
          ],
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
                      lift.timed
                          ? 'Maintain a steady hold. Review the tracked seconds.'
                          : 'Follow your target within 15%. Form corrections come first.',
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
                builder: (_) => Live(
                  widget.j,
                  lift,
                  practice: true,
                  loweringSeconds: drill == 3 && !lift.timed ? lowering : 0,
                  tempoSeconds: drill == 3 && !lift.timed ? pace : 0,
                ),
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
