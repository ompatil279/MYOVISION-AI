import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/pose.dart';
import 'package:myovision/vision/tracking.dart';

void main() {
  test('compare bundled models with upstream pose reference', () {
    final source = Platform.environment['POSE_FIXTURE']!;
    final dir = Directory.systemTemp.createTempSync('pose-check-');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final name in ['pose.jpg', 'pose_test.py']) {
      File('$source/$name').copySync('${dir.path}/$name');
    }
    List run(String task, [Uint8List? data]) {
      if (data != null) File('${dir.path}/input.bin').writeAsBytesSync(data);
      final result = Process.runSync('python', [
        'scripts/pose_fixture.py',
        dir.path,
        task,
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());
      return jsonDecode(result.stdout);
    }

    final expected = run('frames');
    for (final angle in [0, 90, 180, 270]) {
      final w = angle % 180 == 0 ? 1000 : 667, h = 1667 - w;
      CameraImagePlane plane(String key, int width) => CameraImagePlane(
        bytes: File('${dir.path}/$angle.$key').readAsBytesSync(),
        bytesPerRow: width,
      );
      for (final bgra in [true, false]) {
        final frame = CameraImage.fromPlatformInterface(
          CameraImageData(
            format: bgra
                ? const CameraImageFormat(
                    ImageFormatGroup.bgra8888,
                    raw: 1111970369,
                  )
                : const CameraImageFormat(ImageFormatGroup.yuv420, raw: 35),
            width: w,
            height: h,
            planes: bgra
                ? [plane('bgra', 4 * w)]
                : [
                    plane('0', w),
                    plane('1', (w + 1) ~/ 2),
                    plane('2', (w + 1) ~/ 2),
                  ],
          ),
        );
        Tracking infer(CameraImage frame, Tracker tracker, int ms) {
          final crop =
              tracker.crop ??
              locate(
                (run('movenet', prepare(frame, angle)).first as List)
                    .cast<double>(),
              );
          final bytes = prepare(frame, angle, n: 256, roi: crop);
          final input = Float32List.fromList(
            bytes.map((n) => n / 255).toList(),
          );
          final out = run(
            'pose_landmarks_detector',
            input.buffer.asUint8List(),
          );
          return tracker.decode(
            (out[0] as List).cast<double>(),
            (out[1] as List).cast<double>(),
            out[2][0],
            crop,
            1000 / 667,
            luminance(frame),
            ms,
          );
        }

        final tracker = Tracker();
        final result = infer(frame, tracker, 0);
        expect(result.joints, hasLength(33));
        final errors = <double>[];
        for (final i in Tracking.key) {
          final p = result.joints[i];
          if (p.score < .45) continue;
          final rear = screen(p, result.aspect, false);
          final front = screen(p, result.aspect, true);
          expect(front.x, closeTo(1 - rear.x, 1e-9));
          expect(front.y, rear.y);
          final dx = rear.x * 1000 - expected[i][0],
              dy = rear.y * 667 - expected[i][1];
          errors.add(sqrt(dx * dx + dy * dy));
        }
        expect(errors, hasLength(12));
        final mean = errors.reduce((a, b) => a + b) / errors.length;
        expect(mean, lessThan(10));
        expect(errors.reduce(max), lessThan(25));
        if (angle == 0 && bgra) {
          final blank = CameraImage.fromPlatformInterface(
            CameraImageData(
              format: const CameraImageFormat(
                ImageFormatGroup.bgra8888,
                raw: 1111970369,
              ),
              width: w,
              height: h,
              planes: [
                CameraImagePlane(
                  bytes: Uint8List(w * h * 4),
                  bytesPerRow: 4 * w,
                ),
              ],
            ),
          );
          expect(infer(blank, tracker, 50).visible, isFalse);
          expect(tracker.crop, isNull);
          expect(infer(frame, tracker, 100).visible, isTrue);
        }
        stdout.writeln(
          'fixture ${bgra ? "BGRA" : "YUV"} $angle: ${errors.length}/12 mean ${mean.toStringAsFixed(2)} px max ${errors.reduce(max).toStringAsFixed(2)} px',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
