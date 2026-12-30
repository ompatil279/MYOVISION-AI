import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/ui/live.dart';

void main() {
  late Tracker tracker;
  late List<double> raw, world;
  setUp(() {
    tracker = Tracker();
    raw = [
      for (int i = 0; i < 39; i++) ...[128.0, 128.0, 0.0, 6.0, 6.0],
    ];
    world = List.filled(117, 0.0);
    raw[1] = 32;
    raw[136] = raw[141] = 225;
    raw[171] = 32;
  });
  Tracking decode(int ms, {double presence = 1, Crop roi = full}) =>
      tracker.decode(raw, world, presence, roi, .75, 120, ms);
  test('33 joints, world depth and rep mapping survive the crop transform', () {
    raw[55] = 160;
    world[33] = .2;
    world[35] = -.3;
    final p = decode(0, roi: (x: .5, y: .5, size: .8, tilt: pi / 2));
    expect(p.count, 33);
    expect(p.joints[11].wy, closeTo(.2, 1e-6));
    expect(p.joints[11].wz, -.3);
    expect(p.movement[15], closeTo(.6, 1e-5));
    expect(tracker.crop, isNotNull);
  });
  test('projection removes padding and mirrors once', () {
    raw[55] = 80;
    final j = decode(0).joints[11];
    expect(screen(j, .75, false).x, .25);
    expect(screen(j, .75, true).x, .75);
    expect(screen(j, 2, false).y, .5);
  });
  test('smoothing reduces jitter and resets on lost pose', () {
    decode(0);
    raw[55] = 132;
    expect(
      decode(40).joints[11].x,
      allOf(greaterThan(.5), lessThan(132 / 256)),
    );
    expect(decode(60, presence: .1).joints, isEmpty);
    expect(tracker.crop, isNull);
    expect(decode(90).joints[11].x, 132 / 256);
  });
  test('occlusion hides endpoints and prompts placement', () {
    expect(decode(0).guidance, contains('Body in view'));
    raw[138] = raw[143] = -8;
    final p = decode(40);
    expect(p.seen(27), isFalse);
    expect(p.guidance, contains('Step back'));
    expect(p.movement[47], 0);
    raw[58] = raw[63] = -8;
    expect(decode(80).visible, isFalse);
  });
  test('malformed buffers clear the previous pose and crop', () {
    expect(decode(0).visible, isTrue);
    expect(tracker.crop, isNotNull);
    final lost = tracker.decode(
      raw.sublist(0, 171),
      world,
      1,
      full,
      .75,
      120,
      40,
    );
    expect(lost.visible, isFalse);
    expect(tracker.previous, isNull);
    expect(tracker.crop, isNull);
    raw[55] = 132;
    expect(decode(80).joints[11].x, 132 / 256);
    expect(
      tracker.decode(raw, world.sublist(0, 98), 1, full, .75, 120, 120).visible,
      isFalse,
    );
  });
  test('invalid geometry and presence are rejected', () {
    for (final aspect in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        tracker.decode(raw, world, 1, full, aspect, 120, 0).visible,
        isFalse,
      );
    }
    expect(decode(40, presence: 1.1).visible, isFalse);
    expect(decode(80, presence: double.nan).visible, isFalse);
    expect(
      decode(120, roi: (x: .5, y: .5, size: 0.0, tilt: 0.0)).visible,
      isFalse,
    );
  });
  test('nonfinite landmarks are hidden with finite fallback coordinates', () {
    raw[55] = double.nan;
    world[39] = double.infinity;
    final p = decode(0);
    expect(p.visible, isTrue);
    for (final i in [11, 13]) {
      final j = p.joints[i];
      expect(p.seen(i), isFalse);
      expect([j.x, j.y, j.wx, j.wy, j.wz].every((v) => v.isFinite), isTrue);
    }
    expect(p.movement.every((v) => v.isFinite), isTrue);
  });
  test('malformed detector output falls back to full crop', () {
    expect(locate([]), full);
    expect(locate(List.filled(51, double.nan)), full);
  });
  test('brightness prompts', () {
    expect(Tracking([], 1, 25).lighting, contains('dark'));
    expect(Tracking([], 1, 120).lighting, 'Light OK');
    expect(Tracking([], 1, 245).lighting, contains('bright'));
  });
  test('camera permission failures give distinct next steps', () {
    expect(cameraError('CameraAccessDenied'), contains('Allow'));
    expect(
      cameraError('CameraAccessDeniedWithoutPrompt'),
      contains('settings'),
    );
    expect(cameraError('CameraAccessRestricted'), contains('restricted'));
  });
}
