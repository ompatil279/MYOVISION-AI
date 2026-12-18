import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/metrics.dart';
import 'package:myovision/vision/stability.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/tracking.dart';

import 'recognition_test.dart' show sample;

Tracking pose(
  int i, {
  double sag = 0,
  double pan = 0,
  double light = 100,
  double quality = .95,
}) {
  final p = sample(Lift.plank, false);
  for (final id in [11, 13, 15, 23, 25, 27]) {
    final a = p.joints[id];
    p.joints[id] = (
      x: a.x + pan,
      y: a.y + (id == 23 ? sag : 0),
      wx: 0,
      wy: 0,
      wz: 0,
      score: quality,
    );
  }
  return Tracking(p.joints, 1, light);
}

StabilityEngine stream(
  Tracking Function(int) frame, {
  Lift lift = Lift.plank,
  int n = 15,
}) {
  final e = StabilityEngine();
  for (int i = 0; i < n; i++) {
    e.add(frame(i), 100 * i, lift, 0);
  }
  return e;
}

Tracking curl(double degrees) {
  final p = sample(Lift.curl, false);
  final angle = degrees * pi / 180;
  p.joints[15] = (
    x: .4 + .14 * sin(angle),
    y: .40 - .14 * cos(angle),
    wx: 0,
    wy: 0,
    wz: 0,
    score: .95,
  );
  return p;
}

void main() {
  test('all exercises mapped and alternate patterns excluded', () {
    for (final lift in Lift.values) {
      expect(profile(lift).lane, greaterThan(0));
    }
    for (final l in [Lift.lunge, Lift.hammer, Lift.curl]) {
      expect(profile(l).paired, isFalse);
    }
  });
  test('straight hold, image translation and a single glitch', () {
    expect(
      stream((i) => pose(i, pan: i * .005, sag: i == 9 ? .035 : .0005 * sin(i)))
          .score,
      closeTo(100, .001),
    );
  });
  test('poor light, confidence, low cadence and motionless curl abstain', () {
    expect(stream((i) => pose(i, light: 40)).score, isNull);
    expect(stream((i) => pose(i, quality: .60)).score, isNull);
    expect(stream((i) => curl(95), lift: Lift.curl).score, isNull);
    final e = StabilityEngine();
    for (int i = 0; i < 20; i++) {
      e.add(pose(i), 200 * i, Lift.plank, 0);
    }
    expect(e.score, isNull);
  });
  test('sag reduces score, lights hip and gap preserves only history', () {
    final e = stream((i) => pose(i, sag: .05));
    expect(e.flagged, contains(23));
    expect(e.score, lessThan(100));
    final r = e.report();
    double loss = 0, total = 0;
    for (final part in r['parts']) {
      loss += part['lost'];
      total += part['weight'];
    }
    expect(total, closeTo(100, .0001));
    expect(r['score'], closeTo(100 - loss, .0001));
    e.gap();
    expect(e.flagged, isEmpty);
    expect(e.score, isNull);
    expect(e.report(), equals(r));
    e.add(curl(90), 2000, Lift.curl, 0);
    expect(e.report()['score'], isNull);
  });
  test('repeated angular reversals differ from a smooth curl', () {
    final a = stream((i) => curl(150 - i * 6), lift: Lift.curl);
    final b = stream((i) => curl((i ~/ 2).isEven ? 92 : 118), lift: Lift.curl);
    expect(a.score, 100);
    expect(b.score!, lessThan(a.score!));
    expect(b.flagged, contains(13));
    expect(
      b.report()['parts'].any(
        (p) => p['label'].contains('oscillation') && p['lost'] > 0,
      ),
      isTrue,
    );
  });
  test('rep intervals affect only uninterrupted dynamic sets', () {
    final e = StabilityEngine();
    for (int i = 0; i < 52; i++) {
      e.add(
        curl(100 + 40 * cos(i * pi / 10)),
        100 * i,
        Lift.curl,
        i < 5
            ? 0
            : i < 20
            ? 1
            : i < 50
            ? 2
            : 3,
      );
    }
    expect(
      e.report()['parts'].any(
        (p) => p['label'].contains('timing') && p['lost'] > 0,
      ),
      isTrue,
    );
  });
  test('frontal paired raise compares both shoulders only with evidence', () {
    Tracking raise(int i, bool visible) {
      final p = sample(Lift.lateral, false);
      for (int side = 0; side < 2; side++) {
        final x = .4 + side * .2;
        final angle = (side == 0 ? 20 + 4 * i : 5) * pi / 180;
        for (final id in [11, 13, 15, 23]) {
          final r = id == 23 ? 0.0 : (id - 11) * .075;
          p.joints[id + side] = (
            x: x + (side == 0 ? -1 : 1) * r * sin(angle),
            y: id == 23 ? .47 : .25 + r * cos(angle),
            wx: 0,
            wy: 0,
            wz: 0,
            score: side == 0 || visible ? .95 : .2,
          );
        }
      }
      return p;
    }

    final both = stream((i) => raise(i, true), lift: Lift.lateral);
    expect(both.flagged, containsAll([11, 12]));
    final one = stream((i) => raise(i, false), lift: Lift.lateral);
    expect(one.score, 100);
    expect(
      one.report()['parts'].any(
        (p) => p['label'].contains('difference') == true,
      ),
      isFalse,
    );
  });
  test('side-view squat allows smooth knee advance', () {
    final e = stream((i) {
      final p = sample(Lift.squat, false);
      final a = (i * 4 + 5) * pi / 180;
      p.joints[27] = (
        x: .4 + .19 * sin(a),
        y: .66 + .19 * cos(a),
        wx: 0,
        wy: 0,
        wz: 0,
        score: .95,
      );
      return p;
    }, lift: Lift.squat);
    expect(e.score, closeTo(100, .01));
  });
  testWidgets('saved report survives JSON and narrow screens', (t) async {
    final r = jsonDecode(jsonEncode(stream((i) => pose(i, sag: .05)).report()));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: 300, child: StabilityReport(r)),
          ),
        ),
      ),
    );
    expect(find.textContaining('possible bend'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
