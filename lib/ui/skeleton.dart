import 'package:material_ui/material_ui.dart';

import '../vision/tracking.dart';

class Skeleton extends CustomPainter {
  Skeleton(
    this.pose,
    this.mirror, [
    this.flagged = const <int>{},
    this.cued = const <int>{},
    this.bones = true,
  ]);
  final Set<int> flagged, cued;
  final Tracking pose;
  final bool mirror, bones;
  static const paths = [
    [8, 6, 5, 4, 0, 1, 2, 3, 7],
    [9, 10],
    [11, 12, 24, 23, 11],
    [11, 13, 15, 17, 19, 15, 21],
    [12, 14, 16, 18, 20, 16, 22],
    [23, 25, 27, 29, 31, 27],
    [24, 26, 28, 30, 32, 28],
  ];
  @override
  void paint(Canvas canvas, Size size) {
    if (!pose.visible) return;
    final points = pose.joints.map((j) {
      final p = screen(j, pose.aspect, mirror);
      return Offset(p.x * size.width, p.y * size.height);
    }).toList();
    final pen = Paint()..strokeCap = StrokeCap.round;
    for (final path in bones ? paths : const <List<int>>[]) {
      for (int k = 1; k < path.length; k++) {
        final a = path[k - 1], b = path[k];
        if (!pose.seen(a) || !pose.seen(b)) continue;
        canvas.drawLine(
          points[a],
          points[b],
          pen
            ..color = Colors.black54
            ..strokeWidth = 4,
        );
        canvas.drawLine(
          points[a],
          points[b],
          pen
            ..color = Colors.white
            ..strokeWidth = 2,
        );
      }
    }
    for (int i = 0; i < points.length; i++) {
      if (!pose.seen(i)) continue;
      if (cued.contains(i)) {
        canvas.drawCircle(
          points[i],
          17,
          Paint()..color = const Color(0x4858f2d0),
        );
        canvas.drawCircle(
          points[i],
          14,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xff63f4cf),
        );
      } else if (flagged.contains(i)) {
        canvas.drawCircle(
          points[i],
          10,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xffff603d),
        );
      }
      if (!bones) continue;
      final r = Tracking.key.contains(i) ? 4.5 : 2.5;
      canvas.drawCircle(points[i], r + 1, pen..color = Colors.black87);
      canvas.drawCircle(
        points[i],
        r,
        pen
          ..color = pose.joints[i].score >= .75
              ? const Color(0xff55ffd0)
              : Colors.amber,
      );
    }
  }

  @override
  bool shouldRepaint(Skeleton old) =>
      old.bones != bones ||
      old.cued != cued ||
      old.flagged != flagged ||
      old.pose != pose ||
      old.mirror != mirror;
}
