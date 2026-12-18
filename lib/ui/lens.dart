import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../vision/motion.dart';
import '../vision/tracking.dart';
import '../vision/loading.dart';
import 'atlas.dart' show band, palette;

typedef Zone = (int, int, double, double, double);
// Segment, proximal and distal fractions, half-width in torso lengths.
// Draw regional proxies only. Surface video cannot resolve individual fibres.
Zone zone(String name) => switch (name) {
  'Quadriceps' ||
  'Hamstrings' ||
  'Adductor magnus' ||
  'Adductors' => (23, 25, .14, .9, .12),
  'Gluteus maximus' || 'Glutes' || 'Gluteus medius' => (23, 25, -.12, .2, .14),
  'Soleus' || 'Gastrocnemius' => (25, 27, .12, .78, .09),
  'Biceps brachii' ||
  'Triceps' ||
  'Brachialis' ||
  'Anconeus' => (11, 13, .23, .92, .087),
  'Brachioradialis' ||
  'Wrist flexors' ||
  'Wrist extensors' ||
  'Finger flexors' => (13, 15, .08, .9, .065),
  'Rotator cuff' ||
  'Anterior deltoid' ||
  'Middle deltoid' ||
  'Supraspinatus' => (11, 13, -.09, .28, .10),
  'Pectoralis major' || 'Upper trapezius' => (11, 23, .01, .35, .175),
  'Latissimus dorsi' ||
  'Lower trapezius' ||
  'Serratus anterior' => (11, 23, .15, .67, .14),
  _ => (11, 23, .4, .93, .115),
};

class LensPainter extends CustomPainter {
  LensPainter(
    this.pose,
    this.mirror,
    this.lift,
    this.frame,
    this.muscles,
    this.guides,
    this.previous,
  );
  final Tracking pose;
  final Tracking? previous;
  final bool mirror, muscles, guides;
  final Lift lift;
  final HeatFrame? frame;
  @override
  void paint(Canvas c, Size size) {
    if (!pose.visible || (!guides && !muscles)) return;
    Offset at(Tracking p, int i) {
      final pt = screen(p.joints[i], p.aspect, mirror);
      return Offset(pt.x * size.width, pt.y * size.height);
    }

    final light = pose.light >= 48 && pose.light <= 222;
    for (int side = 0; side < 2; side++) {
      final f = Features(pose, side);
      if (!f.has([11, 23])) continue;
      final length = (at(pose, 11 + side) - at(pose, 23 + side)).distance;
      final q = f.quality(lift);
      final assessed = light && q >= .60 && f.matches(lift, false, true);
      if (muscles) {
        final zones = <Zone, int>{};
        for (final (name, _, _) in anatomy[lift]!) {
          final v = assessed ? frame?.values[name] : null;
          final z = zone(name);
          final value = v == null || v.isEmpty
              ? -1
              : v[v.length == 2 ? side : 0];
          zones[z] = math.max(zones[z] ?? -1, value);
        }
        for (final entry in zones.entries) {
          final (a, b, start, end, width) = entry.key;
          if (!f.has([a, b])) continue;
          final u = at(pose, a + side), v = at(pose, b + side);
          final axis = v - u;
          if (axis.distance < 6) continue;
          final radius = math.min(length * width, axis.distance * .4);
          final normal = Offset(-axis.dy, axis.dx) / axis.distance * radius;
          final from = u + axis * start,
              to = u + axis * end,
              mid = Offset.lerp(from, to, .42)!;
          final color = Color(palette[entry.value < 0 ? 0 : band(entry.value)]);
          final path = Path()..moveTo(from.dx, from.dy);
          for (final sign in [1.0, -1.0]) {
            final p = mid + normal * sign * 1.32, e = sign == 1 ? to : from;
            path.cubicTo(p.dx, p.dy, p.dx, p.dy, e.dx, e.dy);
          }
          c.drawPath(
            path,
            Paint()..color = color.withAlpha(entry.value < 0 ? 110 : 177),
          );
          c.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = color,
          );
        }
      }
      if (!guides || !light || q < .75) continue;
      final (joint, tip) = switch (lift.metric) {
        Metric.elbow => (13, 15),
        Metric.knee => (25, lift.pattern == Pattern.legs ? 23 : 27),
        Metric.ankle => (27, 29),
        Metric.shoulder => (11, 13),
        _ => (23, 11),
      };
      final center = at(pose, joint + side);
      final label = TextPainter(
        text: TextSpan(
          text: '${side == 0 ? "L" : "R"} ${f.value(lift).round()}°',
          style: const TextStyle(
            color: Colors.white,
            backgroundColor: Colors.black87,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(c, center + Offset(side == 0 ? -label.width - 8 : 8, -10));
      label.dispose();
      final old = previous;
      if (old == null || !old.seen(tip + side) || !pose.seen(tip + side)) {
        continue;
      }
      final end = at(pose, tip + side), d = end - at(old, tip + side);
      if (d.distance < length * .018 || d.distance > length * .32) continue;
      final unit = d / d.distance, wing = Offset(-unit.dy, unit.dx) * 5;
      final head = end + unit * 24;
      final brush = Paint()
        ..color = const Color(0xff65ffe0)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      c.drawLine(end, head, brush);
      for (final s in [-1.0, 1.0]) {
        c.drawLine(head, head - unit * 8 + wing * s, brush);
      }
    }
  }

  @override
  bool shouldRepaint(LensPainter old) =>
      old.pose != pose ||
      old.mirror != mirror ||
      old.lift != lift ||
      old.frame != frame ||
      old.muscles != muscles ||
      old.guides != guides;
}
