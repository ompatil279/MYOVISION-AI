import 'test_vault.dart';

import 'package:myovision/vision/loading.dart';

import 'dart:math';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/vision/biomechanics.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/ui/metrics.dart';
import 'package:myovision/data/journal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Joint dot(double x, double y, [double z = 0]) =>
    (x: x, y: y, wx: x, wy: y, wz: z, score: .99);
Tracking reference({bool flex = false, bool twist = false}) {
  final j = List.filled(33, dot(.5, .05));
  for (int s = 0; s < 2; s++) {
    double x = .4 + s * .2;
    j[11 + s] = dot(x, .2, twist && s == 1 ? .2 : 0);
    j[13 + s] = dot(x, .35);
    j[15 + s] = flex && s == 0 ? dot(x - .15, .35) : dot(x, .5);
    j[23 + s] = dot(x, .5);
    j[25 + s] = dot(x, .7);
    j[27 + s] = dot(x, .9);
    j[31 + s] = dot(x + .08, .9);
  }
  return Tracking(j, 1, 120);
}

void main() {
  test('two-link inverse kinematics and degenerate cases', () {
    expect(inverseAngle(.3, .4, .5), closeTo(90, 1e-6));
    expect(inverseAngle(.3, .3, .3), closeTo(60, 1e-6));
    expect(inverseAngle(.3, .3, .6), closeTo(180, 1e-6));
    expect(inverseAngle(.3, .3, 1), isNull);
    expect(inverseAngle(0, .3, .3), isNull);
    expect(distance3(dot(0, 0), dot(1, 2, 2)), 3);
    expect(wrap(-358), 2);
    expect(wrap(358), -2);
  });
  test('standing calibration, median and height units', () {
    final c = Calibration();
    for (int i = 0; i < 14; i++) {
      c.add(reference());
    }
    expect(c.ready, isFalse);
    c.add(reference(flex: true));
    expect(c.samples, isEmpty);
    for (int i = 0; i < 15; i++) {
      c.add(reference());
    }
    expect(c.scale(180), closeTo(1.8, 1e-6));
    expect(c.scale(null), isNull);
    expect(c.solve('Elbow', 0, .15 * sqrt(2)), closeTo(90, 1e-6));
    expect(c.solve('Knee', 1, .2 * sqrt(2)), closeTo(90, 1e-6));
    expect(median([1, 100, 2]), 2);
  });
  test('known 90 degree flexion in 250 ms, symmetry, tilt and twist', () {
    final b = Biomechanics(Calibration(), null);
    b.add(reference(), 0, 0);
    b.add(reference(flex: true, twist: true), 250, 1);
    final l = b.joints['Elbow L']!;
    expect(l.angles.span, closeTo(90, 1e-5));
    expect(l.omega.low, closeTo(-360, 1e-4));
    expect(b.turns['Forearm L']!.high, closeTo(360, 1e-5));
    expect(b.differences['Elbow']!.high, closeTo(90, 1e-5));
    expect(b.lean.high, closeTo(0, 1e-6));
    expect(b.rotation.high, closeTo(45, 1e-6));
    expect(b.joints['Ankle R']!.angles.last, closeTo(90, 1e-6));
    expect(b.joints['Knee L']!.angles.last, closeTo(180, 1e-6));
    expect(b.joints['Hip L']!.angles.last, closeTo(180, 1e-6));
    expect(b.joints['Shoulder L']!.angles.last, closeTo(0, 1e-6));
    final tilted = reference();
    tilted.joints[11] = dot(.1, .2);
    tilted.joints[12] = dot(.3, .2);
    b.add(tilted, 500, 1);
    expect(b.lean.high, closeTo(45, 1e-6));
  });
  test('uneven sample times and constant acceleration x=t²', () {
    final path = PathStats();
    path.add(const Point(0, 0), null);
    path.add(const Point(.01, 0), .1);
    path.add(const Point(.09, 0), .2);
    expect(path.distance, closeTo(.09, 1e-8));
    expect(path.speed.last, closeTo(.4, 1e-8));
    expect(path.acceleration.last, closeTo(2, 1e-8));
    path.add(const Point(.9, 0), null);
    expect(path.distance, closeTo(.09, 1e-8));
    expect(path.trail.length, 1);
  });
  test(
    'timestamp rejection, occlusion, trajectory cap and timing variability',
    () {
      final b = Biomechanics(Calibration(), null);
      for (int i = 0; i < 150; i++) {
        b.add(reference(), i * 50, i ~/ 40);
      }
      b.add(reference(), 7450, 5);
      expect(b.frames, 150);
      expect(b.report()['gapMax'], 50);
      expect(b.report()['lightMin'], 120);
      expect(b.paths['Hip L']!.trail.length, 120);
      expect(b.report()['consistency'], 100);
      b.add(Tracking([], 1, 0), 7500, 3);
      b.add(reference(flex: true), 7600, 4);
      expect(b.joints['Elbow L']!.omega.low, 0);
      expect(b.paths['Wrist L']!.distance, 0);
      expect(consistency([1, 3]), 50);
      expect(consistency([1]), isNull);
      expect(consistency([0, 0]), isNull);
    },
  );
  test('v1 migration, preferences, set snapshots and deletion', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = '${dir.path}/journal.db';
    final factory = databaseFactoryFfiNoIsolate;
    final db = await factory.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          await db.execute(
            'CREATE TABLE sessions(id INTEGER PRIMARY KEY,lift TEXT,seconds INTEGER,reps INTEGER,stamp INTEGER)',
          );
          await db.execute(
            'CREATE TABLE prefs(key TEXT PRIMARY KEY,value TEXT)',
          );
          await db.execute("INSERT INTO sessions VALUES(1,'curl',10,3,1)");
        },
      ),
    );
    await db.close();
    final j = await Journal.open(
      protection: const TestVault(),
      factory: factory,
      path: file,
    );
    expect(await j.report(j.entries.single), isNull);
    await j.measurements(177, 72, 12, equipment: Setup.pair, aligned: true);
    await j.save(
      (lift: Lift.curl, seconds: 12, reps: 4, time: DateTime.now()),
      metrics: {'weight': 72.0},
    );
    await j.db.close();
    final next = await Journal.open(
      protection: const TestVault(),
      factory: factory,
      path: file,
    );
    expect(next.setup, Setup.pair);
    expect(next.plane, isFalse);
    expect(next.entries.length, 2);
    expect([next.height, next.weight, next.resistance], [177, 72, 12]);
    await next.measurements(null, null, null);
    expect((await next.report(next.entries.first))!['weight'], 72);
    await next.clear();
    expect(next.entries, isEmpty);
    await next.db.close();
  });
  testWidgets('saved report renders at phone width', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 700);
    addTearDown(t.view.reset);
    final c = Calibration();
    for (int i = 0; i < 15; i++) {
      c.add(reference());
    }
    final b = Biomechanics(c, 180)
      ..add(reference(), 0, 0)
      ..add(reference(flex: true), 100, 1);
    final data = jsonDecode(jsonEncode(b.report()));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showMetrics(ctx, data),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(find.text('Movement report'), findsOneWidget);
    for (int i = 0; i < 10; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -420));
      await t.pumpAndSettle();
    }
    expect(find.text('Entered values'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
