import 'package:vector_math/vector_math_64.dart' show Vector3;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/atlas.dart';
import 'package:myovision/ui/atlas_guide.dart';
import 'package:myovision/ui/guide_pose.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('feet stay level through standing guides and meet the ankle through calf raises', () {
    for (final lift in [
      Lift.squat,
      Lift.row,
      Lift.deadlift,
      Lift.calf,
      Lift.lunge,
    ]) {
      for (final side in [1, -1]) {
        for (final t in [0.0, .25, .5, .75, 1.0]) {
          final pose = GuidePose.at(lift, t);
          final shin = rig(pose)[4 * side]!;
          final foot = guideFoot(shin, pose, side);
          final pivot = Vector3(.12 * side, -.84, 0);
          final ankle = shin.rotation.transformed(pivot) + shin.shift;
          final joined = foot.rotation.transformed(pivot) + foot.shift;
          expect(ankle.distanceTo(joined), lessThan(1e-9));
          final toe = foot.rotation.transformed(Vector3(0, 0, 1));
          if (lift == Lift.calf && t == .5) {
            expect(toe.y, lessThan(-.45));
          } else if (lift == Lift.lunge && side == -1) {
            expect(foot, shin);
          } else if (lift != Lift.calf) {
            expect(toe.y, closeTo(0, .001));
          }
        }
      }
    }
  });
  test('each exercise articulates its primary axis or holds a plank, without scores', () async {
    final surface = Surface(await Atlas.shared);
    for (final l in Lift.values) {
      final home = GuidePose.at(l, 0), end = GuidePose.at(l, .5);
      expect(GuidePose.at(l, 1).xyz, home.xyz);
      expect(end.values, isEmpty);
      if (l.timed) {
        expect(end.xyz, home.xyz);
      } else if (l == Lift.calf) {
        expect(end.footPitch, greaterThan(home.footPitch));
      } else {
        final change = end.angle(l.metric, 0)! - home.angle(l.metric, 0)!;
        expect(change.sign, (l.target - l.home).sign, reason: l.name);
      }
      for (final pose in [home, end]) {
        final recorder = ui.PictureRecorder();
        AtlasPainter(
          surface,
          l,
          pose,
          .85,
          1,
          null,
          true,
        ).paint(ui.Canvas(recorder), const Size(320, 530));
        expect(surface.xy.every((v) => v.isFinite), isTrue);
        recorder.endRecording().dispose();
      }
    }
  });
  testWidgets('3D teaching guide plays, stops and scrubs on a narrow screen', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: AtlasGuide(Lift.squat)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Play movement'));
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Standing up'), findsOneWidget);
    await t.tap(find.byTooltip('Pause guide'));
    await t.pumpAndSettle();
    t.widget<Slider>(find.byType(Slider)).onChanged!(10);
    await t.pump();
    expect(find.text('Descending'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
