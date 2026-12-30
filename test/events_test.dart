import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';

import 'recognition_test.dart' show sample;

void main() {
  test('event order follows counts and cues stay inside their own attempt', () {
    final e = ExerciseEngine(Lift.curl);
    int ms = 0;
    for (final state in [0, 1, 0, 2, 0]) {
      final p = sample(Lift.curl, state == 2);
      if (state == 1) {
        p.joints[15] = (x: .53, y: .465, wx: 0, wy: 0, wz: 0, score: .95);
      }
      for (int i = 0; i < 5; i++) {
        e.update(p, ms += 80);
        if (state == 1 && i == 2) e.noteCue(ms, 'Steady');
      }
    }
    final rows = e.timeline('Standard');
    expect(rows, hasLength(2));
    expect(rows.first['full'], isFalse);
    expect(rows.first['cues'], ['Steady']);
    expect(rows.last['cues'], isEmpty);
    expect(rows.last['rep'], 1);
    for (final r in rows) {
      expect(r['trace'].first.first, 0);
      expect(r['trace'].last.first, r['ms']);
      expect(r['trace'].length, lessThanOrEqualTo(152));
      expect(r['eccMs'] + r['conMs'], r['ms']);
      expect(r['max'] - r['min'], r['range']);
    }
  });
  test('interrupted movements cannot become events', () {
    final e = ExerciseEngine(Lift.squat);
    for (int i = 0; i < 15; i++) {
      if (i == 9) e.interrupt();
      e.update(sample(Lift.squat, i >= 5 && i < 9), i * 90);
    }
    expect(e.timeline('Standard'), isEmpty);
  });
}
