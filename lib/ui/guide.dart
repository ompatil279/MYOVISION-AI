import 'atlas_guide.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/motion.dart';
import '../vision/coach.dart';

class MotionGuide extends StatefulWidget {
  const MotionGuide(this.lift, {super.key});
  final Lift lift;
  @override
  State<MotionGuide> createState() => _MotionGuideState();
}

class _MotionGuideState extends State<MotionGuide>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500),
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lift;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.view, style: Theme.of(context).textTheme.titleMedium),
        Text(pathTip(l)),
        OutlinedButton.icon(
          icon: const Icon(Icons.view_in_ar_outlined),
          label: const Text('Open 3D guide'),
          onPressed: () {
            if (controller.isAnimating) {
              setState(() => controller.stop());
            }
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AtlasGuide(l)),
            );
          },
        ),
        AnimatedBuilder(
          animation: controller,
          builder: (_, child) {
            final t = controller.value;
            return Row(
              children: [
                CustomPaint(size: const Size(134, 120), painter: _Joint(l, t)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.timed
                            ? 'Hold a steady line'
                            : '${l.joint} · ${t < .5 ? l.outward : l.inward}',
                      ),
                      const Text(
                        'Movement illustration only. Use a comfortable range.',
                      ),
                      if (!l.timed)
                        TextButton.icon(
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
                          label: Text(
                            controller.isAnimating ? 'Pause' : 'Play guide',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Joint extends CustomPainter {
  _Joint(this.lift, this.time);
  final Lift lift;
  final double time;
  @override
  void paint(Canvas c, Size size) {
    final t = (1 - cos(time * pi * 2)) / 2;
    final angle = (lift.home + (lift.target - lift.home) * t) * pi / 180;
    const pivot = Offset(66, 60);
    final base = switch (lift) {
      Lift.extension => pi / 2,
      Lift.bench => pi / 2,
      Lift.legExtension || Lift.legCurl => pi,
      Lift.lateral => pi / 2,
      _ => -pi / 2,
    };
    final a = pivot + Offset.fromDirection(base, 42);
    final b =
        pivot +
        Offset.fromDirection(
          base +
              (lift == Lift.legExtension || lift == Lift.lateral
                  ? -angle
                  : angle),
          42,
        );
    final paint = Paint()
      ..color = const Color(0xff648abb)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    c.drawLine(lift.timed ? const Offset(17, 60) : a, pivot, paint);
    c.drawLine(
      pivot,
      lift.timed ? const Offset(115, 60) : b,
      paint..color = const Color(0xff14b398),
    );
    c.drawCircle(pivot, 7, paint..color = const Color(0xffe8ab33));
  }

  @override
  bool shouldRepaint(_Joint old) => old.time != time || old.lift != lift;
}
