import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/tracking.dart';
import 'package:myovision/ui/load_report.dart';

import 'recognition_test.dart' show sample;

const pair = Inputs(Setup.pair, 3, 70, 2, true);
const bw = Inputs(Setup.body, 0, 70, null, false);
Tracking curl(double dx, {bool both = true}) {
  final p = sample(Lift.curl, true);
  final j = p.joints;
  j[15] = (x: .4 + dx, y: .4, wx: 0, wy: 0, wz: 0, score: .95);
  if (both) {
    for (final i in [11, 13, 23]) {
      j[i + 1] = j[i];
    }
    j[16] = (x: .4875, y: .33, wx: 0, wy: 0, wz: 0, score: .95);
  }
  return p;
}

LoadSet run(Tracking frame, Inputs input, {Lift lift = Lift.curl}) {
  final set = LoadSet(lift);
  for (int i = 0; i <= 12; i++) {
    set.add(frame, i * 100, input);
  }
  return set;
}

void main() {
  test('per-muscle phases separate increasing and decreasing curl angles', () {
    final set = LoadSet(Lift.curl);
    final mid = curl(.14, both: false);
    mid.joints[15] = (x: .54, y: .48, wx: 0, wy: 0, wz: 0, score: .95);
    final peak = sample(Lift.curl, true);
    int ms = 0;
    for (final f in [mid, peak, peak, peak, mid, mid]) {
      set.add(f, ms += 100, pair);
    }
    final phases = set.report(pair, true)['byMuscle']['Biceps brachii'];
    expect(phases.keys, containsAll(['Curling', 'Hold', 'Lowering']));
    expect(phases['Lowering'], greaterThan(phases['Curling']));
    expect(
      set.report(const Inputs(Setup.pair, 3, 70, null, false), true)['paired'],
      isNull,
    );
  });
  test('low quality discards sample and breaks time integration', () {
    final f = curl(.175, both: false);
    f.joints[15] = (x: .575, y: .4, wx: 0, wy: 0, wz: 0, score: .50);
    expect(run(f, pair).report(pair, true)['seconds'], isNull);
    final set = LoadSet(Lift.curl);
    set.add(curl(.175), 0, pair);
    set.add(curl(.175), 480, pair);
    expect(set.seconds, 0);
  });

  test('UNM external torque exercise reproduced through camera geometry', () {
    final r = run(curl(.175), pair).report(pair, true);
    expect(r['moments'][0], closeTo(5.15, .005));
    expect(r['moments'][1], closeTo(2.575, .005));
    expect(r['paired'][2], closeTo(100 / 3, 1e-6));
    expect(
      r['sides']['Biceps brachii'][0],
      greaterThan(r['sides']['Biceps brachii'][1]),
    );
    expect(moment(2, 0), 0);
    expect(moment(3, .35), closeTo(2 * moment(1.5, .35), 1e-8));
  });
  test('published traditional push-up endpoints and independent protocol discrepancy', () {
    expect(pushSupport(170), closeTo(.69, 1e-6));
    expect(pushSupport(90), closeTo(.75, 1e-6));
    expect(pushSupport(90) - .64, closeTo(.11, 1e-6));
    expect(
      run(sample(Lift.push, true), bw, lift: Lift.push).current!,
      greaterThan(run(sample(Lift.push, false), bw, lift: Lift.push).current!),
    );
  });
  test('all registered movements include three roles and bounded scores', () {
    for (final l in Lift.values) {
      final input = handLift(l) || l == Lift.deadlift ? pair : bw;
      final set = run(sample(l, l != Lift.plank), input, lift: l);
      final report = set.report(input, false);
      expect(report['seconds'], closeTo(1.2, 1e-6), reason: l.name);
      expect(anatomy[l]!.map((m) => m.$2).toSet(), containsAll(Role.values));
      for (final row in report['groups']) {
        expect(row[2], inInclusiveRange(0, 100));
        expect(row[4], 'Low');
      }
      jsonEncode(report);
    }
  });
  test('missing equipment, body mass or load does not produce a score', () {
    for (final input in [
      const Inputs(Setup.unknown, 20, 70, 2, true),
      const Inputs(Setup.pair, null, 70, 2, true),
      bw,
    ]) {
      final r = run(curl(.175), input).report(input, false);
      expect(r['seconds'], isNull);
      expect(r['groups'][0][2], isNull);
      expect(r['paired'], isNull);
    }
    expect(
      const Inputs(Setup.body, 0, null, null, false).mass(Lift.plank),
      isNull,
    );
    expect(
      const Inputs(Setup.added, 20, 70, null, false).mass(Lift.push),
      isNull,
    );
    expect(const Inputs(Setup.added, 20, 70, null, false).mass(Lift.squat), 90);
  });
  test('gates geometry and bilateral output independently', () {
    for (final i in [
      const Inputs(Setup.pair, 3, 70, null, true),
      const Inputs(Setup.pair, 3, 70, 2, false),
    ]) {
      final r = run(curl(.175), i).report(i, true);
      expect(r['moments'], [null, null]);
      expect(r['groups'][0][4], 'Low');
    }
    final r = run(curl(.175, both: false), pair).report(pair, true);
    expect(r['moments'][1], isNull);
    expect(r['paired'], isNull);
    expect(r['groups'][0][4], 'Moderate');
  });
  test('phase variation, first rep replay and gap exclusion', () {
    final engine = LoadEngine();
    for (int i = 0; i < 8; i++) {
      engine.add(
        sample(Lift.curl, i > 1 && i < 6),
        i * 100,
        i == 7 ? Lift.curl : null,
        pair,
      );
    }
    final set = engine.set!;
    expect(set.phases.keys, containsAll(['Curling', 'Hold']));
    final before = set.seconds;
    engine.add(Tracking([], 1, 0), 900, Lift.curl, pair);
    engine.add(curl(.175), 3000, Lift.curl, pair);
    expect(set.seconds, before);
    expect(set.current, isNull);
    expect(index(.4, Role.primary), greaterThan(index(.2, Role.primary)));
    expect(index(.4, Role.primary), greaterThan(index(.4, Role.secondary)));
  });
  testWidgets(
    'serialized loading chart and confidence render on a small phone',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 740);
      addTearDown(t.view.reset);
      final data = jsonDecode(
        jsonEncode(run(curl(.175), pair).report(pair, true)),
      );
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: LoadReport(data))),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('Moderate confidence'), findsWidgets);
      expect(find.textContaining('Matched means'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
