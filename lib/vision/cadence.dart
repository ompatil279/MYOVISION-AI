import 'dart:collection';

/// Rolling wall time around the pose worker. Never retains pixels or landmarks.
class Cadence {
  final _times = Queue<int>();
  int samples = 0, stale = 0;
  double? _average;
  int _missing = 0;
  void visibility(bool visible) {
    _missing = visible ? 0 : (_missing + 1).clamp(0, 8);
  }

  int interval(bool active) {
    // Back off only after sustained loss. Resume on the first visible pose.
    if (_missing >= 8) return active ? 115 : 180;
    if (!active) return 95;
    if (samples < 8) return 30;
    return ((_average ?? 0) * 1.12).ceil().clamp(30, 100);
  }

  void add(int elapsed) {
    if (elapsed < 0) return;
    samples++;
    if (elapsed > 300) stale++;
    _times.addLast(elapsed);
    if (_times.length > 120) _times.removeFirst();
    _average = _average == null
        ? elapsed.toDouble()
        : .82 * _average! + .18 * elapsed;
  }

  Map<String, int>? report() {
    if (samples < 8) return null;
    final sorted = _times.toList()..sort();
    int percentile(double p) => sorted[(sorted.length * p).ceil() - 1];
    return {
      'window': sorted.length,
      'samples': samples,
      'p50': percentile(.50),
      'p95': percentile(.95),
      'stale': stale,
    };
  }
}

String timingText(Map r) =>
    'Pose processing · last ${r["window"]} frames\nMedian ${r["p50"]} ms · 95th percentile ${r["p95"]} ms\nOver 300 ms · ${r["stale"]} of ${r["samples"]}';
