import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/view_check.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/vision/motion.dart';

Tracking pose(
  double x,
  double z, {
  double light = 128,
  double score = .9,
  bool twist = false,
}) {
  final js = List<Joint>.filled(33, (
    x: .5,
    y: .5,
    wx: 0,
    wy: 0,
    wz: 0,
    score: .95,
  ));
  for (final i in [12, 24]) {
    js[i] = (
      x: .6,
      y: .5,
      wx: twist && i == 24 ? .3 : x,
      wy: 0,
      wz: twist && i == 24 ? 0 : z,
      score: score,
    );
  }
  return Tracking(js, 1, light);
}

void main() {
  test('view needs sustained agreement and distinguishes all three planes', () {
    final c = ViewCheck();
    int ms = 0;
    for (final (p, v) in [
      (pose(.3, 0), 'Frontal plane'),
      (pose(.2, .2), 'Diagonal'),
      (pose(0, .3), 'Side'),
    ]) {
      for (int i = 0; i < 4; i++) {
        c.observe(p, ms += 90);
        expect(c.current, i == 3 ? v : null);
      }
    }
    expect(c.advice(Lift.squat), isNull);
    expect(c.advice(Lift.press), contains('front'));
  });
  test('gaps, glare, occlusion and torso twist suppress guidance', () {
    for (final p in [
      pose(0, .3, score: .4),
      pose(0, .3, light: 240),
      pose(0, .3, twist: true),
      pose(0, 0),
    ]) {
      final c = ViewCheck();
      for (int i = 0; i < 4; i++) {
        c.observe(pose(0, .3), i * 100);
      }
      c.observe(p, 400);
      expect(c.current, isNull);
      c.observe(pose(0, .3), 1400);
      expect(c.current, isNull);
    }
  });
}
