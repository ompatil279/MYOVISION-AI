import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/milestones.dart';

void main() {
  late Milestones m;
  setUp(() => m = Milestones());
  String? tick(
    int progress, {
    bool timed = false,
    bool available = true,
    int? ms,
    int goal = 12,
  }) => m.update(
    ms: ms ?? progress * 2000,
    goal: goal,
    progress: progress,
    timed: timed,
    available: available,
  );
  test('one halfway cue, two left, no duplicate or finish interruption', () {
    expect(tick(6), 'Halfway.');
    expect(tick(6, ms: 18000), isNull);
    expect(tick(10), 'Two reps left.');
    expect(tick(12), isNull);
  });
  test('form cues take priority without queued speech', () {
    expect(tick(6, available: false), isNull);
    expect(tick(6, ms: 18000), isNull);
    expect(tick(7), isNull);
  });
  test('plank uses seconds and respects spacing', () {
    expect(tick(8, timed: true, goal: 15), 'Halfway.');
    expect(tick(10, timed: true, goal: 15), isNull);
    expect(tick(25, timed: true, goal: 30), 'Five seconds left.');
  });
  test('disabled goals and completed targets stay quiet', () {
    expect(tick(0, goal: 0), isNull);
    expect(tick(5, goal: 5), isNull);
  });
}
