import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/biomechanics.dart';
import '../vision/motion.dart';
import '../vision/tracking.dart';

typedef GuideArc = ({Offset pivot, Offset end, double sweep});

GuideArc? guideArc(
  Tracking p,
  Lift lift,
  String phase,
  Size size,
  bool mirror,
  double range,
) {
  if (!p.visible || p.lighting != 'Light OK' || lift.timed) return null;
  final returning = phase == lift.inward || phase == 'At target';
  if (!returning && phase != lift.outward && phase != 'Ready') return null;
  final chain = chains[lift.joint];
  if (chain == null) return null;
  final (a, b, c) = chain;
  // Keep the lower leg fixed on closed-chain knee movements.
  final reverse = lift.pattern == Pattern.legs || lift == Lift.push;
  GuideArc? best;
  double quality = .8;
  for (final side in [0, 1]) {
    final f = Features(p, side);
    final q = f.quality(lift);
    if (q < quality || !f.matches(lift, false, true)) continue;
    Offset at(int id) {
      final point = screen(p.joints[id + side], p.aspect, mirror);
      return Offset(point.x * size.width, point.y * size.height);
    }

    final pivot = at(b),
        u = at(reverse ? c : a) - pivot,
        v = at(reverse ? a : c) - pivot;
    final cross = u.dx * v.dy - u.dy * v.dx;
    if (!cross.isFinite ||
        min(u.distance, v.distance) < 14 ||
        cross.abs() < .10 * u.distance * v.distance) {
      continue;
    }
    final angle = atan2(cross.abs(), u.dx * v.dx + u.dy * v.dy);
    final target = returning
        ? lift.home
        : lift.home + (lift.target - lift.home) * range.clamp(.5, 1);
    final sweep = (target * pi / 180 - angle) * cross.sign;
    final start = returning ? lift.target : lift.home;
    if ((target - start) * (target - angle * 180 / pi) < 0) continue;
    best = (pivot: pivot, end: pivot + v, sweep: sweep);
    quality = q;
  }
  return best;
}

class GhostPainter extends CustomPainter {
  GhostPainter(
    this.p,
    this.lift,
    this.phase,
    this.mirror,
    this.opacity,
    this.range,
  );
  final Tracking p;
  final Lift lift;
  final String phase;
  final bool mirror;
  final double opacity, range;
  @override
  void paint(Canvas canvas, Size size) {
    final arc = guideArc(p, lift, phase, size, mirror, range);
    if (arc == null) return;
    final v = arc.end - arc.pivot;
    final dest =
        arc.pivot + Offset.fromDirection(v.direction + arc.sweep, v.distance);
    final ink = Paint()
      ..color = const Color(0xff76f8ec).withValues(alpha: opacity)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawArc(
      Rect.fromCircle(center: arc.pivot, radius: v.distance),
      v.direction,
      arc.sweep,
      false,
      ink,
    );
    canvas.drawCircle(dest, 8, ink);
    ink.strokeWidth = 10;
    canvas.drawLine(arc.pivot, dest, ink);
    ink
      ..strokeWidth = 3
      ..color = Colors.white.withValues(alpha: opacity);
    canvas.drawCircle(arc.end, 5, ink);
  }

  @override
  bool shouldRepaint(GhostPainter old) =>
      old.p != p ||
      old.phase != phase ||
      old.lift != lift ||
      old.opacity != opacity ||
      old.range != range ||
      old.mirror != mirror;
}
