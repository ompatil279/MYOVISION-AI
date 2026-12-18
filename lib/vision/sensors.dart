import 'dart:async';

/// Adapter boundary only. Providers must map timestamps to the workout clock
/// and calibrate spatial frames before publishing. No hardware is opened here.
enum Signal {
  cameraXYZ,
  emgMillivolts,
  imuAccelerationAndGyro,
  equipmentNewtons,
}

typedef Sample = ({
  String device,
  Signal signal,
  int micros,
  List<double> values,
});

abstract interface class SensorAdapter {
  Stream<Sample> samples();
}

/// Camera triples are metres, IMU vectors are m/s² then rad/s.
/// One channel per device identifier for scalar measurements.
Stream<Sample> checkedSamples(SensorAdapter source) async* {
  final last = <(String, Signal), int>{};
  await for (final s in source.samples()) {
    final key = (s.device, s.signal);
    final n = s.values.length;
    final shape = switch (s.signal) {
      Signal.cameraXYZ => n >= 3 && n % 3 == 0,
      Signal.imuAccelerationAndGyro => n == 6,
      _ => n == 1,
    };
    if (!shape ||
        s.device.trim().isEmpty ||
        s.micros <= (last[key] ?? -1) ||
        s.values.any((v) => !v.isFinite)) {
      continue;
    }
    last[key] = s.micros;
    yield (
      device: s.device,
      signal: s.signal,
      micros: s.micros,
      values: List<double>.unmodifiable(s.values),
    );
  }
}
