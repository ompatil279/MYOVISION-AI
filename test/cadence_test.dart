import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/cadence.dart';

void main() {
  test('backoff requires persistent loss, first reacquisition resets', () {
    final cadence = Cadence();
    for (int i = 0; i < 7; i++) {
      cadence.visibility(false);
    }
    expect(cadence.interval(true), 30);
    cadence.visibility(false);
    expect(cadence.interval(true), 115);
    expect(cadence.interval(false), 180);
    cadence.visibility(true);
    expect(cadence.interval(true), 30);
  });
  test('withholds warmup, backs off costly frames, then recovers', () {
    final c = Cadence();
    for (int i = 0; i < 7; i++) {
      c.add(80);
    }
    expect(c.report(), isNull);
    c.add(80);
    expect(c.interval(true), 90);
    expect(c.interval(false), 95);
    for (int i = 0; i < 30; i++) {
      c.add(10);
    }
    expect(c.interval(true), 30);
  });
  test('bounded nearest rank timing window separates total stale count', () {
    final c = Cadence()
      ..add(-1)
      ..add(301)
      ..add(300);
    for (int i = 1; i <= 120; i++) {
      c.add(i);
    }
    expect(c.report(), {
      'window': 120,
      'samples': 122,
      'p50': 60,
      'p95': 114,
      'stale': 1,
    });
    expect(timingText(c.report()!), contains('1 of 122'));
  });
}
