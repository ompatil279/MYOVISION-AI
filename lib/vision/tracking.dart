import 'dart:math';
import 'dart:typed_data';

// x,y are in the upright, unmirrored padded square. World axes are hip-relative.
typedef Joint = ({
  double x,
  double y,
  double wx,
  double wy,
  double wz,
  double score,
});
typedef Crop = ({double x, double y, double size, double tilt});
const full = (x: .5, y: .5, size: 1.0, tilt: 0.0);
double sigmoid(double v) => 1 / (1 + exp(-v));

Crop locate(List<double> p) {
  if (p.length < 51 || p.any((v) => !v.isFinite)) return full;
  if ([5, 6, 11, 12].any((i) => p[3 * i + 2] < .22)) return full;
  double mid(int i, int k) => (p[3 * i + k] + p[3 * i + 3 + k]) / 2;
  final x = mid(11, 1), y = mid(11, 0), dx = mid(5, 1) - x, dy = mid(5, 0) - y;
  double radius = sqrt(dx * dx + dy * dy) * 1.75;
  if (radius < .09) return full;
  for (int i = 0; i < 17; i++) {
    if (p[3 * i + 2] < .3) continue;
    radius = max(radius, Point(p[3 * i + 1] - x, p[3 * i] - y).magnitude);
  }
  return (
    x: x,
    y: y,
    size: (2.45 * radius).clamp(.32, 1.65),
    tilt: atan2(dx, -dy),
  );
}

class Tracking {
  Tracking(this.joints, this.aspect, this.light);
  final List<Joint> joints;
  final double aspect, light;
  static const key = [11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28];
  bool seen(int i) => joints.length == 33 && joints[i].score >= .45;
  bool get visible => (seen(11) || seen(12)) && (seen(23) || seen(24));
  int get count => joints.where((j) => j.score >= .45).length;
  String get lighting => light < 48
      ? 'Too dark • add light'
      : light > 222
      ? 'Too bright • avoid glare'
      : 'Light OK';
  String get guidance {
    if (!visible) return 'Step into view • show your torso';
    if (!seen(0) || (!seen(27) && !seen(28))) {
      return 'Step back • include head and feet';
    }
    final points = key.where(seen).map((i) => screen(joints[i], aspect, false));
    if (points.any(
      (p) => p.x < .035 || p.x > .965 || p.y < .035 || p.y > .965,
    )) {
      return 'Step back • leave space around you';
    }
    if (((joints[23].x + joints[24].x) / 2 - .5).abs() > .14 * min(1, aspect)) {
      return 'Move to the centre of the frame';
    }
    final nose = screen(joints[0], aspect, false);
    final foot = screen(joints[seen(27) ? 27 : 28], aspect, false);
    if (nose.distanceTo(foot) < .34) {
      return 'Move closer • keep feet in view';
    }
    if (!seen(15) && !seen(16)) return 'Keep your wrists visible';
    return 'Body in view';
  }

  // Adapt MediaPipe indices to the existing exercise counter.
  Float32List get movement {
    final data = Float32List(51);
    if (visible) {
      const ids = [
        0,
        2,
        5,
        7,
        8,
        11,
        12,
        13,
        14,
        15,
        16,
        23,
        24,
        25,
        26,
        27,
        28,
      ];
      for (int i = 0; i < 17; i++) {
        final j = joints[ids[i]];
        data[3 * i] = j.y;
        data[3 * i + 1] = j.x;
        data[3 * i + 2] = seen(ids[i]) ? j.score : 0;
      }
    }
    return data;
  }
}

Point<double> screen(Joint j, double aspect, bool mirror) {
  final x = (j.x - .5) * max(1.0, 1 / aspect) + .5;
  return Point(mirror ? 1 - x : x, (j.y - .5) * max(1.0, aspect) + .5);
}

class Tracker {
  Tracking? previous;
  int last = -1000;
  Crop? crop;
  void clear() {
    previous = null;
    crop = null;
  }

  Tracking decode(
    List<double> raw,
    List<double> world,
    double presence,
    Crop roi,
    double aspect,
    double light,
    int ms,
  ) {
    final old = previous, dt = ms - last;
    last = ms;
    if (raw.length < 172 ||
        world.length < 99 ||
        !aspect.isFinite ||
        aspect <= 0 ||
        !roi.x.isFinite ||
        !roi.y.isFinite ||
        !roi.size.isFinite ||
        roi.size <= 0 ||
        !roi.tilt.isFinite ||
        !presence.isFinite ||
        presence < .55 ||
        presence > 1) {
      clear();
      return Tracking([], aspect, light);
    }
    final c = cos(roi.tilt), s = sin(roi.tilt);
    final result = Tracking(
      List.generate(33, (i) {
        final k = i * 5, w = i * 3;
        final u = (raw[k] / 256 - .5) * roi.size,
            v = (raw[k + 1] / 256 - .5) * roi.size;
        final x = roi.x + c * u - s * v, y = roi.y + s * u + c * v;
        final wx = c * world[w] - s * world[w + 1],
            wy = s * world[w] + c * world[w + 1],
            wz = world[w + 2];
        double score = min(sigmoid(raw[k + 3]), sigmoid(raw[k + 4])) * presence;
        if (!score.isFinite ||
            !wx.isFinite ||
            !wy.isFinite ||
            !wz.isFinite ||
            !x.isFinite ||
            !y.isFinite ||
            (x - .5).abs() > .5 * min(1, aspect) ||
            (y - .5).abs() > .5 * min(1, 1 / aspect)) {
          score = 0;
        }
        if (!x.isFinite ||
            !y.isFinite ||
            !wx.isFinite ||
            !wy.isFinite ||
            !wz.isFinite) {
          return (x: .5, y: .5, wx: 0.0, wy: 0.0, wz: 0.0, score: 0.0);
        }
        final a = old?.joints[i];
        if (a == null ||
            dt > 300 ||
            dt <= 0 ||
            a.score < .45 ||
            score < .45 ||
            old!.aspect != aspect) {
          return (x: x, y: y, wx: wx, wy: wy, wz: wz, score: score);
        }
        final speed = Point(x - a.x, y - a.y).magnitude * 1000 / dt;
        final alpha = 1 - exp(-dt * (.013 + .07 * speed));
        double blend(double from, double to) => from + alpha * (to - from);
        return (
          x: blend(a.x, x),
          y: blend(a.y, y),
          wx: blend(a.wx, wx),
          wy: blend(a.wy, wy),
          wz: blend(a.wz, wz),
          score: score,
        );
      }),
      aspect,
      light,
    );
    if (!result.visible) {
      clear();
      return Tracking([], aspect, light);
    }
    previous = result;
    // The first two auxiliary points describe the hip centre and body circle.
    final dx = (raw[170] - raw[165]) / 256, dy = (raw[171] - raw[166]) / 256;
    final size = 2.5 * sqrt(dx * dx + dy * dy) * roi.size;
    final u = (raw[165] / 256 - .5) * roi.size,
        v = (raw[166] / 256 - .5) * roi.size;
    crop = size >= .25 && size <= 1.7 && u.abs() < .3 && v.abs() < .3
        ? (
            x: roi.x + c * u - s * v,
            y: roi.y + s * u + c * v,
            size: size,
            tilt: roi.tilt + atan2(dx, -dy),
          )
        : null;
    return result;
  }
}
