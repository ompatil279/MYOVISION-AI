import 'dart:math';

import 'motion.dart';
import 'tracking.dart';

/// Orientation of the torso relative to the image plane, not lens calibration.
class ViewCheck {
  String? current, _candidate;
  int _count = 0;
  int? _last;
  void reset() {
    current = _candidate = null;
    _last = null;
    _count = 0;
  }

  void observe(Tracking p, int ms) {
    if (_last != null && (ms <= _last! || ms - _last! > 500)) reset();
    if (!p.visible || p.lighting != 'Light OK') {
      reset();
      return;
    }
    double? tilt(int i) {
      final a = p.joints[i], b = p.joints[i + 1];
      if (!(a.score >= .75 && b.score >= .75)) return null;
      final length = Point(a.wx - b.wx, a.wy - b.wy).magnitude;
      final depth = (a.wz - b.wz).abs();
      if (!length.isFinite || !depth.isFinite || max(length, depth) < .08) {
        return null;
      }
      return atan2(depth, length) * 180 / pi;
    }

    final s = tilt(11), h = tilt(23);
    if (s == null || h == null || (s - h).abs() > 20) {
      reset();
      return;
    }
    final angle = (s + h) / 2;
    final label = angle < 25
        ? 'Frontal plane'
        : angle > 65
        ? 'Side'
        : 'Diagonal';
    if (label != _candidate) {
      reset();
      _candidate = label;
    }
    _last = ms;
    if (++_count >= 4) current = label;
  }

  String? advice(Lift? lift) {
    if (lift == null || current == null) return null;
    final expected = lift.view.split(' •').first;
    if (current == expected ||
        (current == 'Frontal plane' && expected == 'Front')) {
      return null;
    }
    return 'Try a ${expected.toLowerCase()} view. ${lift.view.split(' • ').last}.';
  }
}
