import 'dart:io';

import 'package:myovision/vision/kinematics.dart';

/// Standalone CPU check. No inference, camera, graphics or device estimates.
void main() {
  final data = Signal(null);
  for (int i = 0; i < 900; i++) {
    data.frames.add(ObservationFrame(i * 100, '', const [], const []));
  }
  List<ObservationFrame> original(int start, int end) =>
      data.frames.where((p) => p.ms >= start && p.ms <= end).toList();
  int run(List<ObservationFrame> Function(int, int) query) {
    int total = 0;
    for (int i = 0; i < 5000; i++) {
      final a = (i * 173) % 89900;
      final rows = query(a, a + 3000);
      total += rows.length + rows.first.ms + rows.last.ms;
    }
    return total;
  }

  final expected = run(original);
  for (final method in [original, data.window]) {
    final times = <int>[];
    for (int i = 0; i < 9; i++) {
      final watch = Stopwatch()..start();
      if (run(method) != expected) throw StateError('Window mismatch');
      watch.stop();
      if (i >= 2) times.add(watch.elapsedMicroseconds);
    }
    times.sort();
    stdout.writeln(
      '${method == original ? "linear" : "current"} median ${times[3]} us per 5000 windows (checksum $expected)',
    );
  }
}
