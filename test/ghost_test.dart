import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/ghost.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/tracking.dart';

import 'recognition_test.dart' show sample;

void main() {
  const size = Size(400, 400);
  final l = Lift.squat, p = sample(l, true);
  test('reference flips with camera and follows the return phase', () {
    GuideArc? arc(String phase, bool mirror) =>
        guideArc(p, l, phase, size, mirror, 1);
    final a = arc(l.inward, false)!, b = arc(l.inward, true)!;
    expect(a.sweep.abs(), greaterThan(.2));
    expect(b.sweep, closeTo(-a.sweep, .001));
    expect(a.pivot.dx + b.pivot.dx, closeTo(400, .01));
    expect(arc('Get ready', false), isNull);
    expect(arc(l.outward, false), isNull);
  });
  test('no arc on holds or glare', () {
    expect(
      guideArc(Tracking(p.joints, p.aspect, 240), l, l.inward, size, false, 1),
      isNull,
    );
    expect(guideArc(p, Lift.plank, 'Ready', size, false, 1), isNull);
  });
}
