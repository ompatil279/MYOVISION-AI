import 'motion.dart';

/// Symmetric length ratios relative to the bundled atlas, in bone ID order.
class Twin {
  const Twin._(this.ratios, this.arcs);
  static const standard = Twin._([1, 1, 1, 1], {});
  static const labels = ['Upper arm', 'Forearm', 'Thigh', 'Shin'];
  final List<double> ratios;
  final Map<String, double> arcs;

  factory Twin.read(Map data) {
    final raw = data['ratios'];
    final arcs = data['arcs'];
    double ratio(int i) {
      final v = raw is List && i < raw.length ? raw[i] : null;
      return v is num && v.isFinite ? v.clamp(.85, 1.15).toDouble() : 1;
    }

    final valid = <String, double>{};
    for (final l in Lift.values) {
      final v = arcs is Map ? arcs[l.name] : null;
      if (!l.timed && v is num && v > 0 && v <= 180) {
        valid[l.name] = v.toDouble();
      }
    }
    return Twin._(
      List.unmodifiable(List.generate(4, ratio)),
      Map.unmodifiable(valid),
    );
  }
  Map<String, dynamic> encode() => {'ratios': ratios, 'arcs': arcs};
  // Approximate neutral atlas span in metres, allowing for leg edits.
  double scale(double? cm) =>
      cm == null ? 1 : cm / (175 + 43 * (ratios[2] - 1) + 41 * (ratios[3] - 1));
  double length(int i, double cm) =>
      [31.32, 26.93, 43.05, 41.01][i] * ratios[i] * scale(cm);

  // Relative reach compared with the unmodified 175 cm display reference.
  double lever(bool wholeArm, double? cm) {
    final ratio = wholeArm
        ? (31.32 * ratios[0] + 26.93 * ratios[1]) / 58.25
        : ratios[1];
    return (ratio * scale(cm)).clamp(.7, 1.3).toDouble();
  }
}
