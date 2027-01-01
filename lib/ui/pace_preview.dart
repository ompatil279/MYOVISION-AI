import 'package:material_ui/material_ui.dart';

import '../vision/motion.dart';
import '../vision/performance.dart' show loweringFirst;
import 'design.dart';

class PacePreview extends StatefulWidget {
  const PacePreview(this.lift, this.total, this.down, {super.key});
  final Lift lift;
  final int total, down;
  @override
  State<PacePreview> createState() => _PreviewState();
}

class _PreviewState extends State<PacePreview>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.total * 3),
    animationBehavior: AnimationBehavior.preserve,
  );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && clock.isAnimating) {
      setState(clock.stop);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lift = widget.lift, total = widget.total;
    final split = widget.down > 0;
    final first = loweringFirst(lift) ? widget.down : total - widget.down;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Rehearse your pace',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text('${lift.title} · 3 reps · ${total * 3} s total'),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: clock,
              builder: (context, child) {
                final end = clock.isCompleted;
                final cycles = clock.value * 3;
                final rep = cycles.floor().clamp(0, 2);
                final progress = end ? 1.0 : cycles - rep;
                final returning = split && progress * total >= first;
                final phase = end
                    ? 'Complete'
                    : !split
                    ? 'Full rep'
                    : returning
                    ? lift.inward
                    : lift.outward;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TrainingSurface(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              for (int i = 0; i < 3; i++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: LinearProgressIndicator(
                                      value: i < rep
                                          ? 1
                                          : i == rep
                                          ? progress
                                          : 0,
                                      color: i == rep ? aqua : lilac,
                                      backgroundColor: Colors.white12,
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'REP ${rep + 1} / 3',
                            style: const TextStyle(
                              color: aqua,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.6,
                            ),
                          ),
                          Text(
                            phase,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!reduced)
                            SizedBox(
                              height: 28,
                              child: LayoutBuilder(
                                builder: (_, box) => Stack(
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: split ? first : total,
                                          child: Container(
                                            height: 8,
                                            color: aqua,
                                          ),
                                        ),
                                        if (split)
                                          Expanded(
                                            flex: total - first,
                                            child: Container(
                                              height: 8,
                                              color: lilac,
                                            ),
                                          ),
                                      ],
                                    ),
                                    Positioned(
                                      left: (box.maxWidth - 18) * progress,
                                      child: Container(
                                        width: 18,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white,
                                          border: Border.all(
                                            color: midnight,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Text(
                            split
                                ? '${lift.outward} · $first s\n${lift.inward} · ${total - first} s'
                                : '$total seconds per full repetition',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      featured: true,
                    ),
                    Slider(
                      value: clock.value,
                      semanticFormatterCallback: (v) =>
                          '${(v * 3 * total).toStringAsFixed(1)} seconds',
                      onChanged: (v) {
                        clock.stop();
                        clock.value = v;
                      },
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Restart preview',
                          onPressed: () => setState(clock.reset),
                          icon: const Icon(Icons.replay_rounded),
                        ),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              if (clock.isAnimating) {
                                clock.stop();
                              } else {
                                clock.forward(from: end ? 0 : null);
                              }
                            }),
                            icon: Icon(
                              clock.isAnimating
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(
                              clock.isAnimating
                                  ? 'Pause timing'
                                  : end
                                  ? 'Play again'
                                  : 'Play timing',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            Text(
              'Timing guide only. Drag to inspect a phase. Camera and history stay off.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to practice'),
            ),
          ],
        ),
      ),
    );
  }
}
