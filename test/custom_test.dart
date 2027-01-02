import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/custom.dart';

void main() {
  for (final d in Definition.seeds) {
    test(
      'experimental ${d.name} requires stable endpoints and rejects gaps',
      () {
        final a = AngleTrial(Definition.read(d.encode()))..running = true;
        expect(d.valid, isTrue);
        int ms = 0;
        void step(int? v) => a.step(v?.toDouble(), ms += 100);
        for (final x in [
          d.start,
          d.start,
          d.end,
          d.end,
          null,
          d.start,
          d.start,
        ]) {
          step(x);
        }
        expect(a.result, 0);
        if (d.hold) {
          for (int i = 0; i < 12; i++) {
            step(d.end);
          }
          expect(a.result, 1);
        } else {
          for (final x in [d.end, d.end, d.start, d.start]) {
            step(x);
          }
          expect(a.result, 1);
        }
        a.running = false;
        final n = a.samples.length;
        step(d.start);
        expect(a.samples.length, n);
      },
    );
  }
}
