import 'dart:io';
import 'dart:typed_data';
import 'dart:isolate';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'tracking.dart';

// Preserve aspect ratio. MoveNet returns y,x,confidence in the padded square.
Uint8List prepare(
  CameraImage frame,
  int rotation, {
  int n = 192,
  Crop roi = full,
  Uint8List? buffer,
}) {
  final out = buffer ?? Uint8List(n * n * 3);
  final scale = roi.size / n,
      c = cos(roi.tilt) * scale,
      t = sin(roi.tilt) * scale;
  out.fillRange(0, out.length, 0);
  final w = frame.width, h = frame.height, s = max(w, h);
  final planes = frame.planes;
  int sample(Plane p, int x, int y) =>
      p.bytes[y * p.bytesPerRow + x * (p.bytesPerPixel ?? 1)];
  for (int j = 0; j < n; j++) {
    final row = j + .5 - n / 2;
    for (int i = 0; i < n; i++) {
      final col = i + .5 - n / 2;
      final a = roi.x + c * col - t * row, b = roi.y + t * col + c * row;
      final (u, v) = switch (rotation) {
        90 => (b, 1 - a),
        180 => (1 - a, 1 - b),
        270 => (1 - b, a),
        _ => (a, b),
      };
      final x = (u * s - (s - w) / 2).floor(),
          y = (v * s - (s - h) / 2).floor();
      if (x < 0 || y < 0 || x >= w || y >= h) continue;
      final k = (j * n + i) * 3;
      if (frame.format.group == ImageFormatGroup.bgra8888) {
        final p = planes.first, a = y * p.bytesPerRow + x * 4;
        out[k] = p.bytes[a + 2];
        out[k + 1] = p.bytes[a + 1];
        out[k + 2] = p.bytes[a];
      } else {
        final l = 1.164 * (sample(planes.first, x, y) - 16);
        final cb = sample(planes[1], x ~/ 2, y ~/ 2) - 128,
            cr = sample(planes[2], x ~/ 2, y ~/ 2) - 128;
        out[k] = (l + 1.596 * cr).round().clamp(0, 255);
        out[k + 1] = (l - .392 * cb - .813 * cr).round().clamp(0, 255);
        out[k + 2] = (l + 2.017 * cb).round().clamp(0, 255);
      }
    }
  }
  return out;
}

double luminance(CameraImage frame) {
  final p = frame.planes.first;
  int total = 0, count = 0;
  for (int y = 0; y < frame.height; y += max(1, frame.height ~/ 24)) {
    for (int x = 0; x < frame.width; x += max(1, frame.width ~/ 24)) {
      final k = y * p.bytesPerRow;
      if (frame.format.group == ImageFormatGroup.bgra8888) {
        final a = k + 4 * x;
        total +=
            (29 * p.bytes[a] + 150 * p.bytes[a + 1] + 77 * p.bytes[a + 2]) >> 8;
      } else {
        total += p.bytes[k + x * (p.bytesPerPixel ?? 1)];
      }
      count++;
    }
  }
  return total / count;
}

Float32List output(Interpreter model, int index) {
  final bytes = model.getOutputTensor(index).data;
  return bytes.buffer.asFloat32List(bytes.offsetInBytes, bytes.length ~/ 4);
}

void _worker((SendPort, Uint8List, Uint8List) args) async {
  final inbox = ReceivePort();
  final options = InterpreterOptions()..threads = 2;
  // File-backed interpreters avoid leaking native model buffers on lens changes.
  final dir = Directory.systemTemp.createTempSync('myovision-');
  Interpreter load(String name, Uint8List bytes) {
    final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    return Interpreter.fromFile(file, options: options);
  }

  late final Interpreter detector, model;
  try {
    detector = load('detector', args.$2);
    try {
      model = load('landmarks', args.$3);
    } catch (_) {
      detector.close();
      rethrow;
    }
  } finally {
    options.delete();
    dir.deleteSync(recursive: true);
  }
  final tracker = Tracker(), clock = Stopwatch()..start();
  final input = Float32List(256 * 256 * 3), rgb = Uint8List(256 * 256 * 3);
  int? orientation;
  args.$1.send(inbox.sendPort);
  try {
    await for (final msg in inbox) {
      if (msg == null) break;
      final (frame, rotation, reply) = msg as (CameraImage, int, SendPort);
      try {
        final ms = clock.elapsedMilliseconds;
        if (orientation != rotation || ms - tracker.last > 350) tracker.clear();
        orientation = rotation;
        final aspect = rotation % 180 == 0
            ? frame.width / frame.height
            : frame.height / frame.width;
        var roi = tracker.crop;
        if (roi == null) {
          detector.getInputTensor(0).data = prepare(frame, rotation);
          detector.invoke();
          roi = locate(output(detector, 0));
        }
        prepare(frame, rotation, n: 256, roi: roi, buffer: rgb);
        for (int k = 0; k < rgb.length; k++) {
          input[k] = rgb[k] / 255;
        }
        model.getInputTensor(0).data = input.buffer.asUint8List();
        model.invoke();
        reply.send(
          tracker.decode(
            output(model, 0),
            output(model, 4),
            output(model, 1).first,
            roi,
            aspect,
            luminance(frame),
            ms,
          ),
        );
      } catch (_) {
        reply.send(null);
      }
    }
  } finally {
    detector.close();
    model.close();
    inbox.close();
  }
}

class PoseEngine {
  PoseEngine._(this.port);
  final SendPort port;
  static Future<PoseEngine> open() async {
    final model = await rootBundle.load('assets/movenet.tflite');
    final landmarks = await rootBundle.load(
      'assets/pose_landmarks_detector.tflite',
    );
    final ready = ReceivePort();
    Isolate? startup;
    try {
      startup = await Isolate.spawn(_worker, (
        ready.sendPort,
        Uint8List.sublistView(model),
        Uint8List.sublistView(landmarks),
      ), onError: ready.sendPort);
      return PoseEngine._(
        await ready.first.timeout(const Duration(seconds: 10)) as SendPort,
      );
    } catch (_) {
      startup?.kill(priority: Isolate.immediate);
      rethrow;
    } finally {
      ready.close();
    }
  }

  Future<Tracking> run(CameraImage frame, int rotation) async {
    final reply = ReceivePort();
    try {
      port.send((frame, rotation, reply.sendPort));
      return await reply.first.timeout(const Duration(seconds: 3)) as Tracking;
    } finally {
      reply.close();
    }
  }

  void close() => port.send(null);
}
