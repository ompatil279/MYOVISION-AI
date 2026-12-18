import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/recognition.dart';

void main() {
  test(
    'extend and shorten keep subsecond time and preserve the next preset',
    () {
      final r = RestTimer()
        ..start(0)
        ..adjust(10500, 30);
      expect(r.remaining(10500), 80);
      expect(r.span, 90);
      r.adjust(11000, -15);
      expect(r.end, 75000);
      expect(r.takeAlert(74999), false);
      expect(r.takeAlert(75000), true);
      expect(r.takeAlert(78000), false);
      r.start(80000);
      expect(r.remaining(80000), 60);
      expect(r.span, 60);
    },
  );
  test('skip suppresses alert, extra time after expiry re-arms it', () {
    final r = RestTimer()
      ..start(0)
      ..adjust(58000, -15);
    expect(r.remaining(58000), 0);
    expect(r.takeAlert(58000), true);
    r.adjust(71000, 30);
    expect(r.remaining(71000), 30);
    expect(r.span, 30);
    expect(r.takeAlert(101000), true);
    r.start(110000);
    r.skip();
    expect(r.takeAlert(250000), false);
  });
}
