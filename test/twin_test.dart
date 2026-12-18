import 'test_vault.dart';

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/twin.dart';
import 'package:myovision/vision/twin.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/sensors.dart';
import 'package:myovision/ui/twin.dart';
import 'package:myovision/ui/atlas.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import 'analytics_test.dart' show entry, fixture;
import 'loading_test.dart' show curl, pair;

final custom = Twin.read({
  'ratios': [1.04, 1.08, .97, 1.02],
  'arcs': {'lateral': 82},
});
Map<String, dynamic> demo(int i) {
  final data = fixture(i);
  data['heat'] = {
    'lift': 'lateral',
    'clips': {
      '1': [
        for (int k = 0; k <= 20; k++)
          [
            k * 100,
            pose(k),
            {
              'Middle deltoid': [78, 76],
              'Upper trapezius': [48],
              'Rotator cuff': [25],
              'Obliques': [19],
            },
          ],
      ],
    },
  };
  return data;
}

List<int> pose(int k) {
  final a = .16 + 1.13 * sin(pi * k / 20);
  return [
    200,
    490,
    0,
    -200,
    490,
    0,
    for (final r in [310, 580])
      for (final side in [1, -1]) ...[
        (side * (200 + r * sin(a))).round(),
        (490 - r * cos(a)).round(),
        r == 310 ? 0 : 55,
      ],
    90,
    0,
    0,
    -90,
    0,
    0,
    125,
    -430,
    0,
    -125,
    -430,
    0,
    170,
    -840,
    0,
    -170,
    -840,
    0,
  ];
}

List<TwinSet> sampleSets() => [
  for (int i = 0; i < 10; i++) TwinSet.read(10 - i, entry(i), demo(i)),
];

class Feed implements SensorAdapter {
  @override
  Stream<Sample> samples() async* {
    for (final device in ['A', 'B']) {
      for (final t in [10, 10, 9, 11, 12]) {
        yield (
          device: device,
          signal: Signal.emgMillivolts,
          micros: t,
          values: [t == 11 ? double.nan : 1.0],
        );
      }
    }
  }
}

void main() {
  sqfliteFfiInit();
  test('profile bounds and missing inputs', () {
    final twin = Twin.read({
      'ratios': [9, null, double.nan, .1],
      'arcs': {'squat': 190},
    });
    expect(twin.ratios, [1.15, 1, 1, .85]);
    expect(twin.arcs, isEmpty);
    expect(Twin.standard.length(0, 175), closeTo(31.32, .001));
    expect(Twin.standard.lever(true, null), closeTo(1, .001));
  });
  test('retargeting preserves joint continuity through motion', () {
    for (final k in [0, 5, 10, 20]) {
      final links = rig(HeatFrame(k, pose(k), {}), custom);
      for (final v in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]) {
        expect(
          links[0]!.rotation.transformed(v).distanceTo(v),
          lessThan(1e-12),
        );
      }
      Vector3 point(int id, Vector3 v) =>
          links[id]!.rotation.transformed(v) + links[id]!.shift;
      final a = Vector3(.2, .49, 0), b = Vector3(.29, .19, 0);
      expect(point(1, b).distanceTo(point(2, b)), lessThan(1e-8));
      expect(
        point(1, a).distanceTo(point(1, b)),
        closeTo(a.distanceTo(b) * 1.04, 1e-6),
      );
    }
  });
  test('forearm changes curl estimate only with supporting evidence', () {
    final f = Features(curl(.14), 0);
    final base = estimate(f, Lift.curl, pair)!;
    final scaled = estimate(
      f,
      Lift.curl,
      Inputs(Setup.pair, 3, 70, 2, true, twin: custom, height: 175),
    )!;
    expect(
      scaled.drives[Driver.main],
      closeTo(base.drives[Driver.main]! * custom.lever(false, 175), .0001),
    );
    expect(scaled.torque, base.torque);
    expect(
      estimate(
        f,
        Lift.curl,
        Inputs(Setup.pair, null, 70, 2, true, twin: custom),
      ),
      isNull,
    );
  });
  test(
    'earlier median excludes selected and does not invent sparse values',
    () {
      final rows = sampleSets();
      expect(Reference(Lift.lateral, Twin.standard, rows).range, 73);
      expect(Reference(Lift.lateral, custom, rows).range, 82);
      expect(
        Reference(Lift.lateral, Twin.standard, rows.sublist(7)).range,
        isNull,
      );
      expect(Reference(Lift.curl, Twin.standard, rows).range, isNull);
    },
  );
  test(
    'device timestamps remain independent and invalid input is dropped',
    () async {
      final result = await checkedSamples(Feed()).toList();
      expect(result.map((s) => s.micros), [10, 12, 10, 12]);
    },
  );
  test('profile survives a SQLite restart and history deletion', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<Journal> open() => Journal.open(
      protection: const TestVault(),
      factory: databaseFactoryFfiNoIsolate,
      path: '${dir.path}/t.db',
    );
    final j = await open();
    await j.saveTwin(custom);
    await j.save(entry(0), metrics: demo(0));
    await j.db.close();
    final next = await open();
    expect((await twinHistory(next)).single.preview!.xyz, pose(10));
    await next.clear();
    expect(next.twin.encode(), custom.encode());
    await next.db.close();
  });
  testWidgets('small phone opens replay and custom reference', (t) async {
    t.view.physicalSize = const Size(320, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final j = (await t.runAsync(() async {
      final j = await Journal.open(
        protection: const TestVault(),
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );
      await j.save(entry(0), metrics: demo(0));
      return j;
    }))!;
    await t.pumpWidget(MaterialApp(home: TwinView(j, sampleSets())));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Replay in 3D'));
    await t.pumpAndSettle();
    await t.tap(find.text('Replay in 3D'));
    await t.pump();
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.byTooltip('Play'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Patterns'));
    await t.pumpAndSettle();
    await t.tap(find.text('Patterns'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.runAsync(j.db.close);
  });
}
