// Orthographic projection stress test. No synthetic repetitions or endpoint padding.
import 'dart:io';
import 'dart:math';
import 'dart:convert';

import 'package:myovision/vision/tracking.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';

Future<void> main() async {
  final clips = jsonDecode(await utf8.decoder.bind(stdin).join()) as List;
  const missing = (x: 0.0, y: 0.0, wx: 0.0, wy: 0.0, wz: 0.0, score: 0.0);
  for (final degrees in [0, 45, 90]) {
    final c = cos(degrees * pi / 180), s = sin(degrees * pi / 180);
    for (final split in ['all', 'test']) {
      int autoExact = 0,
          n = 0,
          correct = 0,
          exact = 0,
          error = 0,
          frames = 0,
          skipped = 0;
      double difference = 0;
      final labels = <String, int>{};
      for (final row in clips) {
        if (split != 'all' && row['split'] != split) continue;
        n++;
        final auto = ExerciseEngine(), manual = ExerciseEngine(Lift.squat);
        final seq = row['points'] as List;
        final origin = seq.first[6];
        for (int i = 0; i < seq.length; i++) {
          final joints = List<Joint>.filled(33, missing);
          for (int k = 0; k < 12; k++) {
            final point = seq[i][k];
            final double x = (point[0] - origin[0]) / 1000,
                y = (point[1] - origin[1]) / 1000,
                z = (origin[2] - point[2]) / 1000;
            final u = c * x + s * y, w = c * y - s * x;
            joints[Tracking.key[k]] = (
              x: .5 + u / 2.6,
              y: .5 + z / 2.6,
              wx: u,
              wy: z,
              wz: w,
              score: 1.0,
            );
          }
          final pose = Tracking(joints, 1, 128);
          auto.update(pose, i * 40);
          manual.update(pose, i * 40);
          for (int side = 0; side < 2; side++) {
            final knee = Features(pose, side).knee;
            if (row['valid'][i] != true || !knee.isFinite) {
              skipped++;
              continue;
            }
            difference += (knee - (row['knees'][i][side] as double)).abs();
            frames++;
          }
        }
        final name = auto.selected?.name ?? 'unresolved';
        labels[name] = (labels[name] ?? 0) + 1;
        if (auto.selected == Lift.squat) correct++;
        if (auto.selected == Lift.squat && auto.reps == 1) autoExact++;
        if (manual.reps == 1) exact++;
        error += (manual.reps - 1).abs();
      }
      stdout.writeln(
        jsonEncode({
          'degreesFromSide': degrees,
          'split': split,
          'clips': n,
          'selected': labels,
          'identified': correct,
          'identifiedAndOneRep': autoExact,
          'manualExact': exact,
          'manualCountMae': error / n,
          'kneeMae': difference / frames,
          'validSideFrames': frames,
          'excluded': skipped,
        }),
      );
    }
  }
}
