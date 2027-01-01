import 'package:material_ui/material_ui.dart';

import '../data/journal.dart';
import '../data/motion_archive.dart';
import '../vision/loading.dart';
import '../vision/motion.dart';
import '../vision/motion_profile.dart';
import 'design.dart';
import 'live.dart';
import 'motion_replay.dart';

class MotionStudio extends StatefulWidget {
  const MotionStudio(this.journal, {this.initial, super.key});
  final Journal journal;
  final Lift? initial;
  @override
  State<MotionStudio> createState() => _MotionStudioState();
}

class _MotionStudioState extends State<MotionStudio> {
  late Lift lift =
      widget.initial ??
      widget.journal.entries.where((e) => !e.lift.timed).firstOrNull?.lift ??
      Lift.squat;
  late Future<List<MotionProfile>> archive = motionArchive(
    widget.journal,
    lift,
  );
  int selected = 0;
  MotionProfile? pin;

  void refresh(Lift next) {
    setState(() {
      lift = next;
      selected = 0;
      pin = null;
      archive = motionArchive(widget.journal, next);
    });
  }

  String stamp(MotionProfile p) {
    final loc = MaterialLocalizations.of(context);
    return '${loc.formatMediumDate(p.time)} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(p.time))}';
  }

  Future<void> choose(
    List<MotionProfile> options, {
    required bool reference,
  }) async {
    final pick = await showModalBottomSheet<MotionProfile>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .75,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                reference ? 'Choose a reference' : 'Choose a set',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              Text(
                reference
                    ? 'Only sets with matching side, variation, view, equipment and entered load.'
                    : 'Recent qualifying sets, newest first. Each side is assessed separately.',
              ),
              for (final p in options)
                Card(
                  child: ListTile(
                    title: Text(stamp(p)),
                    subtitle: Text(
                      '${p.side} · ${p.key.variation} · ${p.key.view}\n${p.key.setup} · ${p.key.load} kg\n${p.reps.length} reps · ${p.median.seconds} · ${p.median.span.round()}°',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, p),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || pick == null) return;
    setState(() {
      if (reference) {
        pin = pick;
      } else {
        selected = options.indexOf(pick);
        pin = null;
      }
    });
  }

  Future<void> camera([MotionProfile? reference]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Live(
          widget.journal,
          lift,
          reference: reference,
          practice: reference != null,
        ),
      ),
    );
    if (mounted) refresh(lift);
  }

  Widget instructions() => TrainingSurface(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Capture a reference',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text('1   ${lift.view}'),
        const SizedBox(height: 10),
        const Text(
          '2   Before starting, open Body & resistance. Choose body weight only or enter the total free weight and equipment.',
        ),
        const SizedBox(height: 10),
        const Text(
          '3   Save at least three complete, clearly tracked reps on the same side. Keep the camera view stable.',
        ),
        const SizedBox(height: 10),
        const Text(
          'Repeat the same setup for a second set to compare. Practice sets are never saved.',
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => camera(),
          icon: const Icon(Icons.videocam_rounded),
          label: const Text('Record a set without video'),
        ),
      ],
    ),
  );

  Widget studio(List<MotionProfile> profiles) {
    if (profiles.isEmpty) {
      return Column(
        children: [
          const ListTile(
            leading: Icon(Icons.timeline),
            title: Text('No qualifying traces yet'),
            subtitle: Text(
              'Checks the latest 20 saved sets for this exercise. Holds, missing setup and unreliable traces are excluded.',
            ),
          ),
          instructions(),
        ],
      );
    }
    final p = profiles[selected];
    final others = profiles.where((r) => r != p && r.key == p.key).toList();
    final b = pin ?? others.firstOrNull;
    final j = widget.journal;
    final compatible =
        p.key.setup == j.setup.label &&
        p.key.load == (j.resistance ?? (j.setup == Setup.body ? 0 : null));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(stamp(p)),
          subtitle: Text(
            '${p.reps.length} of ${p.total} attempts · ${p.side} · ${p.key.load} kg external',
          ),
          trailing: const Icon(Icons.unfold_more_rounded),
          onTap: () => choose(profiles, reference: false),
        ),
        if (b != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.compare_arrows_rounded),
            title: const Text('Reference set'),
            subtitle: Text(stamp(b)),
            trailing: const Icon(Icons.expand_more_rounded),
            onTap: () => choose(others, reference: true),
          )
        else
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'No matching second set. Select a rep to compare with your set median.',
            ),
          ),
        MotionReplay(p, reference: b, joint: lift.joint),
        TrainingSurface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Practice against this set',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Use the solid curve’s set median from ${stamp(p)}. Match ${p.side.toLowerCase()} side, ${p.key.view.toLowerCase()} view and ${p.key.variation.toLowerCase()} variation.',
              ),
              Text('${p.key.setup} · ${p.key.load} kg external'),
              const SizedBox(height: 10),
              Text(
                compatible
                    ? 'Three practice reps. Keep guides on and tempo off for range or duration feedback.'
                    : 'Restore this set’s equipment and load in Body & resistance to enable practice.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: compatible ? () => camera(p) : null,
                icon: const Icon(Icons.center_focus_strong),
                label: const Text('Start reference practice'),
              ),
              TextButton.icon(
                onPressed: () => camera(),
                icon: const Icon(Icons.add),
                label: const Text('Save another camera set'),
              ),
            ],
          ),
        ),
        const ExpansionTile(
          title: Text('How to read the chart'),
          children: [
            Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'The median curve is computed at each percentage of elapsed time. Range uses each rep’s maximum minus minimum sampled angle. The mean gap averages absolute differences at 41 positions. Differences can reflect timing or camera perspective. A previous set is not an ideal movement target. Stay within your comfortable range.',
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Motion Studio'),
      actions: [
        IconButton(
          tooltip: 'Reload sets',
          onPressed: () => refresh(lift),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
            children: [
              DropdownButton<Lift>(
                isExpanded: true,
                value: lift,
                items: [
                  for (final l in Lift.values)
                    if (!l.timed)
                      DropdownMenuItem(value: l, child: Text(l.title)),
                ],
                onChanged: (l) {
                  if (l != null) refresh(l);
                },
              ),
              FutureBuilder<List<MotionProfile>>(
                future: archive,
                builder: (_, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: TextButton(
                        onPressed: () => refresh(lift),
                        child: const Text('Unable to read sets · Retry'),
                      ),
                    );
                  }
                  return studio(snapshot.requireData);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
