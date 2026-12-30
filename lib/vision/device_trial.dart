import 'dart:async';

import 'package:flutter/services.dart';

/// Local, foreground-only snapshots during a voluntary camera test.
class DeviceTrial {
  static const channel = MethodChannel('myovision/device');
  static const states = {
    'Android': [
      'none',
      'light',
      'moderate',
      'severe',
      'critical',
      'emergency',
      'shutdown',
    ],
    'iOS': ['nominal', 'fair', 'serious', 'critical'],
  };
  int samples = 0, thermalSamples = 0;
  int? first, last, peak, started, ended;
  String? os;
  bool clean = true, busy = false, closed = false;
  int next = 0;

  Future<void> poll(int now, {bool finalReading = false}) async {
    if (closed || busy || (!finalReading && now < next)) return;
    busy = true;
    next = now + 15000;
    Map? data;
    try {
      data = await channel
          .invokeMapMethod('sample')
          .timeout(const Duration(seconds: 1));
    } on Exception {
      data = null;
    } finally {
      busy = false;
    }
    if (!closed) record(now, data);
  }

  void record(int now, Map? data) {
    if (started != null && (now < ended! || now - ended! > 20000)) {
      clean = false;
    }
    started ??= now;
    ended = now;
    samples++;
    final system = data?['os'];
    final names = states[system];
    if (names == null || (os != null && os != system)) {
      clean = false;
      return;
    }
    os = system;
    final status = data?['thermal'];
    if (status is int && status >= 0 && status < names.length) {
      thermalSamples++;
      if (peak == null || status > peak!) peak = status;
    }
    final value = data?['level'];
    if (data?['unplugged'] != true ||
        value is! int ||
        value < 0 ||
        value > 100 ||
        (last != null && value > last!)) {
      clean = false;
      return;
    }
    first ??= value;
    last = value;
  }

  int get elapsedSeconds => ((ended ?? 0) - (started ?? 0)) ~/ 1000;
  int? get drop =>
      clean && first != null && samples >= 2 && elapsedSeconds >= 60
      ? first! - last!
      : null;
  String? get peakLabel => peak == null ? null : states[os]![peak!];
  String get summary {
    final seconds = elapsedSeconds;
    final state = peak == null ? 'unavailable' : '$os · ${states[os]![peak!]}';
    final charge = drop != null
        ? '$first% → $last% · ${first! - last!} percentage points'
        : 'unavailable · needs ≥60 s of uninterrupted unplugged samples';
    return 'Device test · $seconds s\nPeak thermal state · $state ($thermalSamples/$samples samples)\nBattery drop · $charge\nWhole phone readings. A zero change may reflect rounding.';
  }
}
