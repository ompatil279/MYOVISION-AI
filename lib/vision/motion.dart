import 'dart:math';

enum Lift {
  squat('Squat', 'Quadriceps', 'Glutes', 11, 110),
  curl('Biceps curl', 'Biceps', 'Forearms', 5, 75),
  push('Push-up', 'Chest', 'Triceps', 5, 105),
  lunge('Reverse lunge', 'Glutes', 'Quadriceps', 11, 115),
  press('Shoulder press', 'Shoulders', 'Triceps', 5, 105),
  extension('Triceps extension', 'Triceps', 'Shoulders', 5, 85);

  const Lift(
    this.title,
    this.primary,
    this.secondary,
    this.start,
    this.flexion,
  );
  final String title, primary, secondary;
  final int start, flexion;
  String get joint => start == 11 ? 'Knee' : 'Elbow';
}

double? angle(List<double> data, int i) {
  if ([i, i + 2, i + 4].any((n) => data[3 * n + 2] < .4)) return null;
  Point<double> at(int n) => Point(data[3 * n], data[3 * n + 1]);
  final a = at(i) - at(i + 2), b = at(i + 4) - at(i + 2);
  if (a.magnitude < .04 || b.magnitude < .04) return null;
  return acos(
        ((a.x * b.x + a.y * b.y) / (a.magnitude * b.magnitude)).clamp(-1, 1),
      ) *
      180 /
      pi;
}

class Counter {
  Counter(this.lift);
  final Lift lift;
  int reps = 0;
  int? side;
  double? degrees;
  int _stage = 0, _stable = 0;
  Duration? last;
  void resetTracking() {
    side = null;
    degrees = null;
    _stage = 0;
    _stable = 0;
    last = null;
  }

  void update(List<double> points, Duration now) {
    if (last != null && now - last! > const Duration(milliseconds: 800)) {
      resetTracking();
    }
    final index = lift.start;
    side ??= angle(points, index) != null
        ? index
        : angle(points, index + 1) != null
        ? index + 1
        : null;
    degrees = side == null ? null : angle(points, side!);
    if (degrees == null) {
      _stable = 0;
      return;
    }
    last = now;
    final reached = _stage == 1 ? degrees! <= lift.flexion : degrees! >= 150;
    _stable = reached ? _stable + 1 : 0;
    if (_stable < 2) return;
    _stable = 0;
    if (++_stage == 3) {
      reps++;
      _stage = 1;
    }
  }
}
