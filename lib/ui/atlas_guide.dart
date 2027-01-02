import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/motion.dart';
import 'body.dart';
import 'guide_pose.dart';

class AtlasGuide extends StatefulWidget {
  const AtlasGuide(this.lift, {super.key});
  final Lift lift;
  @override
  State<AtlasGuide> createState() => _GuideState();
}

class _GuideState extends State<AtlasGuide>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  int step = 0;
  @override
  void initState() {
    super.initState();
    controller.addListener(() {
      final next = (controller.value * 100).round();
      if (next != step) setState(() => step = next);
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lift;
    final phase = l.timed ? l.outward : (step < 50 ? l.outward : l.inward);
    return Scaffold(
      appBar: AppBar(title: Text(l.title)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (ctx, box) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: max(410, box.maxHeight - 228),
                  child: Body(
                    l,
                    frame: GuidePose.at(l, step / 100),
                    initialYaw: l.view.startsWith('Front') ? 0.22 : pi * .36,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(phase, style: Theme.of(ctx).textTheme.headlineSmall),
                      if (!l.timed)
                        Row(
                          children: [
                            IconButton.filled(
                              tooltip: controller.isAnimating
                                  ? 'Pause guide'
                                  : 'Play movement',
                              onPressed: () => setState(() {
                                if (controller.isAnimating) {
                                  controller.stop();
                                } else {
                                  controller.repeat();
                                }
                              }),
                              icon: Icon(
                                controller.isAnimating
                                    ? Icons.pause
                                    : Icons.play_arrow,
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                value: step.toDouble(),
                                max: 100,
                                semanticFormatterCallback: (v) =>
                                    '${v.round()} percent',
                                onChanged: (v) {
                                  controller.stop();
                                  controller.value = v / 100;
                                  setState(() {});
                                },
                              ),
                            ),
                          ],
                        ),
                      const Text(
                        'Educational model · Mint shows primary muscles, violet secondary and blue stabilizers.',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l == Lift.hammer || l == Lift.curl
                            ? 'The model shows elbow motion only. Grip rotation is omitted.'
                            : 'Illustrative path. Equipment and floor contact are omitted.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
