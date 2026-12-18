import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/ui/lens.dart';

import 'recognition_test.dart' show sample;
import 'loading_test.dart' show pair, bw;

void main() {
  test('Inclined rows reject horizontal pushups and extensions reject a squat cycle', () {
    for (final (selected, observed) in [
      (Lift.row, Lift.push),
      (Lift.legExtension, Lift.squat),
      (Lift.bench, Lift.push),
      (Lift.calf, Lift.squat),
      (Lift.legCurl, Lift.legExtension),
    ]) {
      final e = ExerciseEngine(selected);
      int ms = 0;
      for (final state in [false, true, false]) {
        for (int i = 0; i < 6; i++) {
          e.update(sample(observed, state), ms += 80);
        }
      }
      expect(e.reps, 0, reason: selected.title);
    }
  });

  test(
    'Two observed short returns stay separate from full reps and tracking loss',
    () {
      final engine = ExerciseEngine(Lift.curl);
      int ms = 0;
      void move(int state) {
        final p = sample(Lift.curl, state == 2);
        if (state == 1) {
          p.joints[15] = (x: .53, y: .465, wx: 0, wy: 0, wz: 0, score: .95);
        }
        for (int i = 0; i < 5; i++) {
          engine.update(state == 3 ? Tracking([], 1, 0) : p, ms += 80);
        }
      }

      for (final step in [0, 1, 0, 1, 0, 2, 0, 1, 3, 0]) {
        move(step);
      }
      expect(engine.reps, 1);
      expect(engine.incomplete, 2);
    },
  );
  test(
    'Unseen toes, dark frames and unknown resistance withhold estimates',
    () {
      final p = sample(Lift.calf, true);
      p.joints[31] = p.joints[0];
      expect(Features(p, 0).quality(Lift.calf), 0);
      expect(pair.mass(Lift.legExtension), isNull);
      final set = LoadSet(Lift.curl);
      final x = sample(Lift.curl, true);
      set.add(x, 0, pair);
      set.add(x, 120, pair);
      expect(set.heat, isNotEmpty);
      set.add(Tracking(x.joints, 1, 10), 200, pair);
      expect(set.heat, isEmpty);
      expect(bw.mass(Lift.bench), isNull);
    },
  );
  test(
    'Camera heat follows mirror transform and hides on tracking loss',
    () async {
      final p = sample(Lift.curl, true);
      final set = LoadSet(Lift.curl)
        ..add(p, 0, pair)
        ..add(p, 100, pair);
      final heat = HeatFrame.capture(p, 100, set);
      for (final mirror in [true, false]) {
        for (final visible in [true, false]) {
          final rec = ui.PictureRecorder();
          LensPainter(
            visible ? p : Tracking([], 1, 0),
            mirror,
            Lift.curl,
            heat,
            true,
            false,
            null,
          ).paint(ui.Canvas(rec), const ui.Size(400, 400));
          final pic = rec.endRecording();
          final img = await pic.toImage(400, 400);
          final bytes = (await img.toByteData())!;
          int opacity(int x) => bytes.getUint8((400 * 132 + x) * 4 + 3);
          expect(
            opacity(mirror ? 240 : 160),
            visible ? greaterThan(0) : equals(0),
          );
          expect(opacity(mirror ? 160 : 240), 0);
          img.dispose();
          pic.dispose();
        }
      }
    },
  );
}
