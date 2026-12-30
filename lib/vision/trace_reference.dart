/// Only compare complete, well-tracked cycles with a shared side and variation.
bool comparableTrace(Map row) {
  final quality = row['quality'], points = row['trace'];
  if (row['tracked'] != true ||
      row['full'] != true ||
      quality is! num ||
      !quality.isFinite ||
      quality < .8 ||
      quality > 1 ||
      ![0, 1].contains(row['side']) ||
      row['variation'] is! String ||
      points is! List ||
      points.length < 3) {
    return false;
  }
  int last = -1;
  for (final p in points) {
    if (p is! List || p.length != 2 || p[0] is! int || p[1] is! int) {
      return false;
    }
    final time = p[0] as int, angle = p[1] as int;
    if (time <= last ||
        angle < 0 ||
        angle > 180 ||
        (last >= 0 && time - last > 300)) {
      return false;
    }
    last = time;
  }
  return points.first[0] == 0 && last == row['ms'];
}

Map? earlierTrace(List<Map> rows, int index) {
  final current = rows[index];
  if (!comparableTrace(current)) return null;
  for (int i = 0; i < index; i++) {
    final r = rows[i];
    if (r['side'] == current['side'] &&
        r['variation'] == current['variation'] &&
        comparableTrace(r)) {
      return r;
    }
  }
  return null;
}

/// Match the nearest recorded sample by fractional cycle time.
int nearestSample(List trace, double fraction) {
  final t = trace.last[0] * fraction;
  int best = 0;
  for (int i = 1; i < trace.length; i++) {
    if ((trace[i][0] - t).abs() < (trace[best][0] - t).abs()) best = i;
  }
  return best;
}
