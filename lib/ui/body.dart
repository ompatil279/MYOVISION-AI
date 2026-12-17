import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../vision/motion.dart';

const mint = Color(0xff60f0c1), violet = Color(0xffb59aff);

class Body extends StatefulWidget {
  const Body(this.lift, {super.key, this.compact = false});
  final Lift lift;
  final bool compact;
  @override
  State<Body> createState() => _BodyState();
}

class _BodyState extends State<Body> {
  double yaw = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragUpdate: widget.compact
        ? null
        : (e) => setState(() => yaw += e.delta.dx * .018),
    onDoubleTap: widget.compact ? null : () => setState(() => yaw = 0),
    child: CustomPaint(
      painter: _Figure(widget.lift, yaw),
      child: const SizedBox.expand(),
    ),
  );
}

// Perspective projection of bilateral muscle volumes, painted far to near.
class _Figure extends CustomPainter {
  _Figure(this.lift, this.yaw);
  final Lift lift;
  final double yaw;
  @override
  void paint(Canvas c, Size size) {
    final scale = min(size.width / 180, size.height / 315);
    c.translate(size.width / 2, size.height / 2);
    c.scale(scale);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withAlpha(32);
    for (int i = 0; i < 4; i++) {
      c.drawCircle(Offset.zero, 72 + i * 19, ring);
    }
    c.drawOval(const Rect.fromLTWH(-65, 138, 130, 16), ring);
    final parts = <({double z, VoidCallback draw})>[];
    void volume(
      double x,
      double y,
      double z,
      double w,
      double h, [
      String group = '',
      double tilt = 0,
    ]) {
      final depth = z * cos(yaw) - x * sin(yaw), k = 520 / (520 - depth);
      final center = Offset((x * cos(yaw) + z * sin(yaw)) * k, y * k);
      final color = group == lift.primary
          ? mint
          : group == lift.secondary
          ? violet
          : const Color(0xff678398);
      parts.add((
        z: depth,
        draw: () {
          c.save();
          c.translate(center.dx, center.dy);
          c.rotate(tilt * cos(yaw));
          c.scale(w * k, h * k);
          final brush = Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.28, -.35),
              radius: .8,
              colors: [
                Color.lerp(color, Colors.white, .18)!,
                color,
                Color.lerp(color, const Color(0xff071620), .76)!,
              ],
            ).createShader(const Rect.fromLTWH(-1, -1, 2, 2));
          c.drawCircle(Offset.zero, 1, brush);
          c.restore();
        },
      ));
    }

    volume(0, -129, 0, 14, 19);
    volume(0, -108, 0, 10, 14);
    volume(0, -69, 0, 28, 42);
    volume(0, -34, 0, 22, 32);
    volume(0, -9, 0, 25, 19);
    for (final s in [-1.0, 1.0]) {
      volume(s * 14, -85, 14, 15, 13, 'Chest', s * .12);
      volume(s * 14, -74, -13, 14, 28, 'Back', s * .23);
      for (int i = 0; i < 4; i++) {
        volume(s * 7, -64 + i * 12, 16, 6.7, 6, "Core");
      }
      volume(s * 34, -88, 0, 12, 14, 'Shoulders');
      volume(s * 42, -64, 6, 8, 18, 'Biceps', -s * .34);
      volume(s * 42, -64, -6, 8, 19, 'Triceps', -s * .34);
      volume(s * 55, -31, 1, 7, 21, 'Forearms', -s * .4);
      volume(s * 67, -3, 1, 6, 11, '', -s * .38);
      volume(s * 13, -6, -14, 14, 16, 'Glutes');
      volume(s * 15, 31, 7, 13, 34, 'Quadriceps', -s * .07);
      volume(s * 15, 33, -6, 12, 32, 'Hamstrings', -s * .07);
      volume(s * 18, 66, 1, 8, 10);
      volume(s * 19, 99, -4, 9, 29, 'Calves');
      volume(s * 20, 107, 3, 6, 31);
      volume(s * 21, 139, 6, 9, 7);
    }
    parts.sort((a, b) => a.z.compareTo(b.z));
    for (final p in parts) {
      p.draw();
    }
  }

  @override
  bool shouldRepaint(_Figure old) => old.yaw != yaw || lift != old.lift;
}
