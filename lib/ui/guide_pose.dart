import 'dart:math';

import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../vision/loading.dart';
import '../vision/motion.dart';

/// Educational joint directions for the original segmented atlas only.
/// No scores, athlete samples or saved frames are produced by this model.
class GuidePose extends HeatFrame {
  GuidePose(List<int?> points, this.footPitch, this.lift)
    : super(0, points, const {});
  final double footPitch;
  final Lift lift;

  bool levelFoot(int side) => switch (lift) {
    Lift.legCurl || Lift.legExtension || Lift.plank || Lift.push => false,
    Lift.lunge => side == 1,
    _ => true,
  };

  factory GuidePose.at(Lift lift, double progress) {
    final u = (1 - cos(progress.clamp(0, 1) * 2 * pi)) / 2;
    double rad(double deg) => deg * pi / 180;
    // Sagittal angles start down, positive towards the front.
    Vector3 sagittal(double deg) => Vector3(0, -cos(rad(deg)), sin(rad(deg)));
    final lean = switch (lift) {
      Lift.squat => 5 + 30 * u,
      Lift.lunge => 8.0,
      Lift.deadlift => 5 + 52 * u,
      Lift.row => 54.0,
      Lift.push => 69 + 10 * u,
      Lift.plank => 77.0,
      Lift.bench => -90.0,
      Lift.legCurl => 90.0,
      _ => 0.0,
    };
    final data = List<int?>.filled(36, null);
    void put(int i, Vector3 v) {
      for (int k = 0; k < 3; k++) {
        data[3 * i + k] = (v[k] * 1000).round();
      }
    }

    for (int side = 0; side < 2; side++) {
      final sign = side == 0 ? 1.0 : -1.0;
      Vector3 frontal(double deg) =>
          Vector3(sign * sin(rad(deg)), -cos(rad(deg)), 0);
      final hip = Vector3(sign * .09, 0, 0);
      final shoulder = Vector3(
        sign * .20,
        .49 * cos(rad(lean)),
        .49 * sin(rad(lean)),
      );
      var upper = frontal(8),
          lower = sagittal(8),
          thigh = sagittal(3),
          shin = sagittal(-3);
      switch (lift) {
        case Lift.curl:
        case Lift.hammer:
          upper = sagittal(3);
          lower = sagittal(13 + 116 * u);
        case Lift.lateral:
          upper = frontal(10 + 78 * u);
          lower = frontal(6 + 74 * u);
        case Lift.press:
        case Lift.pull:
          final v = lift == Lift.press ? u : 1 - u;
          upper = frontal(78 + 85 * v);
          lower = frontal(184 + 4 * v);
        case Lift.extension:
          upper = sagittal(169);
          lower = sagittal(185 + 105 * u);
        case Lift.squat:
          thigh = sagittal(6 + 77 * u);
          shin = sagittal(-4 - 20 * u);
          upper = sagittal(35 + 52 * u);
          lower = sagittal(52 + 40 * u);
        case Lift.lunge:
          thigh = sagittal(side == 0 ? 25 + 60 * u : -24 + 20 * u);
          shin = sagittal(side == 0 ? -5 - 5 * u : -30 - 54 * u);
        case Lift.deadlift:
          thigh = sagittal(5 + 28 * u);
          shin = sagittal(-4 - 7 * u);
          upper = lower = sagittal(2);
        case Lift.row:
          upper = sagittal(5 - 70 * u);
          lower = sagittal(9 + 5 * u);
          thigh = sagittal(17);
          shin = sagittal(-12);
        case Lift.legExtension:
          thigh = sagittal(90);
          shin = sagittal(5 + 79 * u);
          upper = lower = frontal(15);
        case Lift.legCurl:
          thigh = sagittal(-90);
          shin = sagittal(-95 - 90 * u);
          upper = sagittal(90);
          lower = sagittal(76);
        case Lift.bench:
          thigh = sagittal(80);
          shin = sagittal(3);
          upper = frontal(169 - 86 * u);
          lower = frontal(184 + 5 * u);
        case Lift.push:
        case Lift.plank:
          thigh = shin = sagittal(-lean);
          upper = sagittal(lift.timed ? 0 : -6 - 64 * u);
          lower = sagittal(lift.timed ? 90 : 4 + 6 * u);
        case Lift.calf:
          thigh = shin = sagittal(0);
      }
      final elbow = shoulder + upper * .31, knee = hip + thigh * .43;
      put(side, shoulder);
      put(2 + side, elbow);
      put(4 + side, elbow + lower * .27);
      put(6 + side, hip);
      put(8 + side, knee);
      put(10 + side, knee + shin * .41);
    }
    return GuidePose(data, lift == Lift.calf ? rad(30 * u) : 0, lift);
  }
}
