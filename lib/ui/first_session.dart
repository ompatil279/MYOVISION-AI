import 'body.dart';

import 'package:material_ui/material_ui.dart';

import '../data/adaptive.dart';
import '../data/journal.dart';
import '../vision/loading.dart';
import 'design.dart';
import 'live.dart';
import 'planner.dart';
import 'guide.dart';

class FirstSession extends StatefulWidget {
  const FirstSession(this.j, {super.key});
  final Journal j;
  @override
  State<FirstSession> createState() => _SetupState();
}

class _SetupState extends State<FirstSession> {
  int focus = 0, gear = 0, experience = 0;
  @override
  Widget build(BuildContext context) {
    final plan = suggest(
      FocusArea.values[focus],
      gear == 0 ? Setup.body : Setup.pair,
      experience == 0 ? CheckIn.lighter : CheckIn.usual,
      [],
      null,
    ).map((s) => s.step).toList();
    final lift = plan.first.lift;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        title: const Text('First workout'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TrainingSurface(
              LayoutBuilder(
                builder: (ctx, box) {
                  final showFigure =
                      box.maxWidth >= 260 &&
                      MediaQuery.textScalerOf(ctx).scale(16) < 25;
                  return Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'STARTER PLAN',
                              style: TextStyle(
                                color: aqua,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            AnimatedSwitcher(
                              duration: StudioStyle.motion(
                                ctx,
                                StudioStyle.switchTime,
                              ),
                              child: Text(
                                lift.title,
                                key: ValueKey(lift),
                                style: StudioStyle.display,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'First movement · ${plan.length} sets in your draft',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      if (showFigure)
                        Expanded(
                          flex: 5,
                          child: SizedBox(
                            height: 140,
                            child: CustomPaint(
                              painter: const Orbit(),
                              child: AnimatedSwitcher(
                                duration: StudioStyle.motion(
                                  ctx,
                                  StudioStyle.enterTime,
                                ),
                                child: Body(
                                  lift,
                                  key: ValueKey(lift),
                                  compact: true,
                                  twin: widget.j.twin,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              featured: true,
            ),
            Text('Choose a focus', style: title),
            ModeStrip(
              const ['Balanced', 'Upper body', 'Lower body'],
              focus,
              (i) => setState(() => focus = i),
            ),
            Text('Available today', style: title),
            ModeStrip(
              const ['Body weight', 'Two dumbbells'],
              gear,
              (i) => setState(() => gear = i),
            ),
            Text('Experience', style: title),
            ModeStrip(
              const ['New · lighter', 'Experienced'],
              experience,
              (i) => setState(() => experience = i),
            ),
            const SizedBox(height: 12),
            TrainingSurface(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Camera check · ${lift.title}', style: title),
                  Text(
                    'Prop the phone upright. Face a light and keep hands and feet visible. ${lift.view}',
                  ),
                  MotionGuide(lift, key: ValueKey(lift)),
                  const Text(
                    'Check the skeleton before starting. The countdown waits for a clear view. Muscle colour estimates engagement from movement, not EMG or force.',
                  ),
                ],
              ),
            ),
            const Text(
              'Practice uses the camera on this device. No video or practice set is saved. You can skip the camera and edit the plan.',
            ),
            FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Live(widget.j, lift, practice: true),
                ),
              ),
              icon: const Icon(Icons.center_focus_strong),
              label: Text('Practise ${lift.title}'),
            ),
            const Divider(),
            Text('Starter draft', style: title),
            for (final step in plan) Text(step.description),
            const Text(
              'Review targets and resistance. Choices apply to this draft only.',
            ),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Planner(widget.j, initial: plan),
                ),
              ),
              child: const Text('Edit starter routine'),
            ),
          ],
        ),
      ),
    );
  }
}
