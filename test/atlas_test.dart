import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/atlas.dart';
import 'package:myovision/ui/body.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/motion.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import 'loading_test.dart' show curl, pair, bw;
import 'recognition_test.dart' show sample;

void main() {
  test('replay requires opt-in but live heat still works', () {
    final e = LoadEngine();
    for (int i = 0; i <= 15; i++) {
      e.add(curl(.175), 100 * i, Lift.curl, pair, reps: i == 15 ? 1 : 0);
    }
    expect(e.tape.live!.values, isNotEmpty);
    expect(e.tape.report(), isNull);
  });
  test('sample angle excludes hidden, collapsed and absent joints', () {
    final xyz = List<int?>.filled(36, null);
    xyz.setRange(0, 3, [0, 100, 0]);
    xyz.setRange(6, 9, [0, 0, 0]);
    xyz.setRange(12, 15, [100, 0, 0]);
    final f = HeatFrame(0, xyz, {});
    expect(f.angle(Metric.elbow, 0), 90);
    expect(f.angle(Metric.elbow, 1), isNull);
    expect(f.angle(Metric.ankle, 0), isNull);
    xyz[12] = 0;
    expect(f.angle(Metric.elbow, 0), isNull);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'every exercise target maps to a selectable GLB region on each side',
    () async {
      final atlas = await Atlas.shared;
      expect(atlas.indices.length ~/ 3, lessThan(13000));
      expect(atlas.indices.every((i) => i < atlas.owner.length), isTrue);
      for (final side in [-1, 1]) {
        final names =
            atlas.regions
                .where((r) => r.side == side)
                .map((r) => r.name)
                .toSet()
              ..remove('');
        expect(names, functions.keys.toSet());
        for (final lift in Lift.values) {
          expect(
            names.map((n) => regionName(n, lift)),
            containsAll(anatomy[lift]!.map((m) => m.$1)),
          );
        }
      }
    },
  );
  test(
    'front and back hit tests use visible triangles at the same pixel',
    () async {
      final surface = Surface(await Atlas.shared);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (final yaw in [0.0, pi]) {
        AtlasPainter(
          surface,
          Lift.curl,
          null,
          yaw,
          1,
          null,
          true,
        ).paint(canvas, const Size(300, 560));
        final hit = surface.pick(const Offset(225, 167))!;
        expect(hit.side, yaw == 0 ? 1 : -1);
        expect(hit.name, yaw == 0 ? 'Biceps brachii' : 'Triceps');
        expect(surface.pick(Offset.zero), isNull);
      }
      recorder.endRecording().dispose();
    },
  );
  test(
    'retargeting rotates the left forearm independently around its elbow',
    () {
      final xyz = List<int?>.filled(36, null);
      xyz.setRange(6, 9, [290, 190, 0]);
      xyz.setRange(12, 15, [290, 190, 270]);
      final links = rig(HeatFrame(0, xyz, {}));
      final arm = links[2]!;
      final elbow = Vector3(.29, .19, 0);
      final wrist = Vector3(.36, -.07, 0);
      expect(
        (arm.rotation.transformed(elbow) + arm.shift).distanceTo(elbow),
        lessThan(.00001),
      );
      expect(
        (arm.rotation.transformed(wrist) + arm.shift).z,
        closeTo(elbow.distanceTo(wrist), .00001),
      );
      expect(links[-2]!.rotation.isIdentity(), isTrue);
    },
  );
  test('four assessed bands reserve grey for missing estimates', () {
    expect([0, 9, 10, 29, 30, 49, 50, 69, 70, 84, 85, 100].map(band), [
      1,
      1,
      1,
      1,
      2,
      2,
      3,
      3,
      4,
      4,
      4,
      4,
    ]);
  });
  test('auto recognition includes first rep, bilateral comparison needs uninterrupted evidence', () {
    final e = LoadEngine(retain: true);
    for (int i = 0; i <= 15; i++) {
      e.add(
        curl(.175),
        i * 100,
        i < 15 ? null : Lift.curl,
        pair,
        reps: i == 15 ? 1 : 0,
      );
    }
    final first = e.tape.clips[1]!;
    expect(first.length, 16);
    expect(first[1].values['Biceps brachii'], hasLength(1));
    final split = first.last.values['Biceps brachii']!;
    expect(split[0], greaterThan(split[1]));
    e.gap();
    expect(e.tape.live, isNull);
    for (int i = 16; i <= 20; i++) {
      e.add(curl(.175), i * 100, Lift.curl, pair, reps: i == 20 ? 2 : 1);
    }
    expect(e.tape.live!.values['Biceps brachii'], hasLength(1));
    final report = jsonDecode(jsonEncode(e.tape.report()));
    expect(report['clips'].keys, orderedEquals(['1', '2']));
    expect(
      HeatFrame.read(report['clips']['1'].last).values['Biceps brachii'],
      split,
    );
  });
  test('missing resistance leaves a pose with no fabricated low demand', () {
    final engine = LoadEngine(retain: true);
    for (int i = 0; i < 12; i++) {
      engine.add(curl(.175), 100 * i, Lift.curl, bw);
    }
    expect(engine.tape.live!.values, isEmpty);
    expect(engine.tape.report(), isNull);
  });
  test('bounded hold playback and live cadence are independent', () {
    final engine = LoadEngine(retain: true);
    for (int i = 0; i < 2000; i++) {
      engine.add(sample(Lift.plank, false), 50 * i, Lift.plank, bw);
    }
    expect(engine.tape.live!.time, 99950);
    expect(engine.tape.clips[0], hasLength(900));
    expect(engine.tape.truncated, isTrue);
    expect(jsonEncode(engine.tape.report()).length, lessThan(600000));
  });
  testWidgets('select, rotate, zoom and play a saved rep on a narrow phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final e = LoadEngine(retain: true);
    for (int i = 0; i <= 15; i++) {
      e.add(
        curl(.175),
        i * 100,
        Lift.curl,
        pair,
        reps: i == 15 ? 1 : 0,
        cue: i == 5 ? 'Tempo cue' : null,
      );
    }
    await t.pumpWidget(
      MaterialApp(home: HeatReplay(jsonDecode(jsonEncode(e.tape.report())))),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Back'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Zoom in'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Select muscle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Biceps brachii'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Next sample'));
    await t.pump();
    expect(find.text('Sample 2 / 16'), findsOneWidget);
    await t.tap(find.byTooltip('Previous sample'));
    await t.pump();
    await t.tap(find.text('1.0×'));
    await t.pumpAndSettle();
    await t.tap(find.text('0.5×').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Play'));
    await t.pump();
    for (int i = 0; i < 115; i++) {
      await t.pump(const Duration(milliseconds: 35));
    }
    expect(find.textContaining('Right '), findsOneWidget);
    await t.ensureVisible(find.text('Tempo cue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tempo cue'));
    await t.pumpAndSettle();
    expect(find.text('Sample 6 / 16'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
