import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/recognition.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test('spoken preview uses rep and hold units', () {
    expect(
      const PlannedSet(Lift.squat, 1).spokenPreview,
      'Up next. Squat. 1 rep.',
    );
    expect(
      const PlannedSet(Lift.plank, 15).spokenPreview,
      endsWith('15 seconds.'),
    );
  });
  test('one preview per rest, independent of finish alert and extensions', () {
    final r = RestTimer()..start(0);
    expect(r.takePreview(49000), false);
    expect(r.takePreview(50000), true);
    expect(r.takePreview(51000), false);
    r.adjust(52000, 30);
    expect(r.takePreview(80000), false);
    expect(r.takeAlert(90000), true);
    r.start(100000, overrideSeconds: 30);
    expect(r.takePreview(122000), true);
  });
  test('skip late, cancelled and short resumed rests', () {
    final r = RestTimer()..start(0);
    expect(r.takePreview(53500), false);
    r.start(0, overrideSeconds: 10);
    expect(r.takePreview(1000), false);
    r.start(0);
    r.skip();
    expect(r.takePreview(50000), false);
  });
}
