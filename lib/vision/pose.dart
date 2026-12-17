import 'dart:typed_data';
import 'dart:isolate';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

// Preserve aspect ratio. MoveNet returns y,x,confidence in the padded square.
Uint8List prepare(CameraImage frame, int rotation) {
  final out = Uint8List(192 * 192 * 3);
  final w = frame.width, h = frame.height, s = max(w, h);
  final planes = frame.planes;
  int sample(Plane p, int x, int y) =>
      p.bytes[y * p.bytesPerRow + x * (p.bytesPerPixel ?? 1)];
  for (int j = 0; j < 192; j++) {
    for (int i = 0; i < 192; i++) {
      final (u, v) = switch (rotation) {
        90 => (j, 191 - i),
        180 => (191 - i, 191 - j),
        270 => (191 - j, i),
        _ => (i, j),
      };
      final x = ((u + .5) * s / 192 - (s - w) / 2).floor(),
          y = ((v + .5) * s / 192 - (s - h) / 2).floor();
      if (x < 0 || y < 0 || x >= w || y >= h) continue;
      final k = (j * 192 + i) * 3;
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

void _worker((SendPort, Uint8List) args) async {
  final inbox = ReceivePort();
  final model = Interpreter.fromBuffer(args.$2);
  args.$1.send(inbox.sendPort);
  try {
    await for (final msg in inbox) {
      if (msg == null) break;
      final (frame, rotation, reply) = msg as (CameraImage, int, SendPort);
      try {
        model.getInputTensor(0).data = prepare(frame, rotation);
        model.invoke();
        final output = model.getOutputTensor(0).data;
        reply.send(
          Float32List.fromList(
            output.buffer.asFloat32List(output.offsetInBytes, 51),
          ),
        );
      } catch (_) {
        reply.send(null);
      }
    }
  } finally {
    model.close();
    inbox.close();
  }
}

class PoseEngine {
  PoseEngine._(this.port);
  final SendPort port;
  static Future<PoseEngine> open() async {
    final model = await rootBundle.load('assets/movenet.tflite');
    final ready = ReceivePort();
    try {
      await Isolate.spawn(_worker, (
        ready.sendPort,
        model.buffer.asUint8List(),
      ), onError: ready.sendPort);
      return PoseEngine._(
        await ready.first.timeout(const Duration(seconds: 10)) as SendPort,
      );
    } finally {
      ready.close();
    }
  }

  Future<List<double>> run(CameraImage frame, int rotation) async {
    final reply = ReceivePort();
    try {
      port.send((frame, rotation, reply.sendPort));
      return await reply.first.timeout(const Duration(seconds: 3))
          as List<double>;
    } finally {
      reply.close();
    }
  }

  void close() => port.send(null);
}
