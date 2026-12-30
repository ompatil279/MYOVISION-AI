import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/deadline.dart';

void main() {
  testWidgets(
    'new frames extend expiry, cancellation releases a stale callback',
    (t) async {
      final clock = FrameDeadline(
        () => t.binding.clock.now().millisecondsSinceEpoch,
        550,
      );
      var seen = 0;
      clock.refresh(() => seen = -1);
      await t.pump(const Duration(milliseconds: 400));
      clock.refresh(() => seen = 1);
      await t.pump(const Duration(milliseconds: 549));
      expect(seen, 0);
      await t.pump(const Duration(milliseconds: 1));
      expect(seen, 1);
      clock.refresh(() => seen = 2);
      clock.cancel();
      await t.pump(const Duration(seconds: 1));
      expect(seen, 1);
    },
  );
}
