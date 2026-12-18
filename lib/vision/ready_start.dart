import 'motion.dart';
import 'tracking.dart';

/// The capture clock drives countdown and freshness. No delayed callback
/// can start a workout after cancellation or camera disposal.
class ReadyStart {
  int seconds = 0;
  bool armed = false;
  int? _since, _last;
  int? remaining;
  void reset() {
    _since = _last = remaining = null;
  }

  void cancel() {
    armed = false;
    reset();
  }

  void arm() {
    reset();
    armed = seconds > 0;
  }

  bool observe(Tracking p, int ms, Lift? lift) {
    if (!armed) return false;
    if (_last != null && (ms <= _last! || ms - _last! > 500)) reset();
    final visible =
        p.visible &&
        p.light >= 48 &&
        p.light <= 222 &&
        (lift == null
            ? p.guidance == 'Body in view'
            : [0, 1].any((side) {
                final f = Features(p, side);
                return f.quality(lift) >= .72 && f.matches(lift, false, true);
              }));
    if (!visible) {
      reset();
      return false;
    }
    _last = ms;
    _since ??= ms;
    final left = seconds * 1000 - (ms - _since!);
    if (left > 0) {
      remaining = (left / 1000).ceil();
      return false;
    }
    cancel();
    return true;
  }
}
