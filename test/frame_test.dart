import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/pose.dart';

CameraImagePlane plane(List<int> values, int stride) =>
    CameraImagePlane(bytes: Uint8List.fromList(values), bytesPerRow: stride);
void main() {
  test('BGRA preserves RGB order, row padding and rotation', () {
    final frame = CameraImage.fromPlatformInterface(
      CameraImageData(
        format: const CameraImageFormat(
          ImageFormatGroup.bgra8888,
          raw: 1111970369,
        ),
        width: 2,
        height: 2,
        planes: [
          plane([
            1,
            2,
            3,
            255,
            4,
            5,
            6,
            255,
            0,
            0,
            7,
            8,
            9,
            255,
            10,
            11,
            12,
            255,
            0,
            0,
          ], 10),
        ],
      ),
    );
    expect(prepare(frame, 0).take(3), [3, 2, 1]);
    expect(prepare(frame, 90).take(3), [9, 8, 7]);
    expect(prepare(frame, 180).take(3), [12, 11, 10]);
    expect(prepare(frame, 270).take(3), [6, 5, 4]);
    expect(luminance(frame), lessThan(15));
  });
  test('Android neutral YUV frame is letterboxed', () {
    final frame = CameraImage.fromPlatformInterface(
      CameraImageData(
        format: const CameraImageFormat(ImageFormatGroup.yuv420, raw: 35),
        width: 4,
        height: 2,
        planes: [
          plane(List.filled(8, 235), 4),
          plane([128, 128], 2),
          plane([128, 128], 2),
        ],
      ),
    );
    final result = prepare(frame, 0);
    expect(luminance(frame), 235);
    expect(result.length, 192 * 192 * 3);
    expect(result.take(3), [0, 0, 0]);
    expect(result.skip(192 * 96 * 3).take(3), [255, 255, 255]);
  });
}
