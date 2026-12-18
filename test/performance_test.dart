import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/performance_report.dart';
import 'package:myovision/vision/coach.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/performance.dart';
import 'package:myovision/vision/stability.dart';
import 'package:myovision/vision/tracking.dart';

import 'coach_test.dart' show motion;
import 'recognition_test.dart' show sample;

class Trial {
  final engine = Performance();
  final stability = StabilityEngine();
  int time = 0;
  void frame(Tracking p, {Lift? lift = Lift.curl, double confidence = 1}) {
    time += 100;
    stability.add(p, time, lift, 0);
    engine.add(
      p,
      time,
      lift,
      stability,
      confidence: confidence,
      variation: Variation.standard,
    );
  }

  void curl({
    int up = 10,
    int down = 10,
    double arc = 95,
    int hold = 0,
    double drift = 0,
    Lift? lift = Lift.curl,
  }) {
    void add(double x) =>
        frame(motion(158 - arc * x, drift: x * drift), lift: lift);
    for (int i = 0; i < 5; i++) {
      add(0);
    }
    for (int i = 1; i <= up; i++) {
      add(i / up);
    }
    for (int i = 0; i < hold; i++) {
      add(1);
    }
    for (int i = 1; i <= down; i++) {
      add(1 - i / down);
    }
    for (int i = 0; i < 5; i++) {
      add(0);
    }
  }

  Map<String, dynamic> get report => engine.report(Variation.standard)!;
  Map get left => report['sides'].first;
}

Trial demo() {
  final t = Trial();
  for (final i in [10, 11, 10, 12, 13]) {
    t.curl(up: i, down: 12);
  }
  t.curl(up: 14, down: 13, arc: 80, drift: .11);
  t.curl(up: 19, down: 15, arc: 70, drift: .13, hold: 5);
  t.curl(up: 15, down: 14, arc: 77, drift: .12, hold: 4);
  return t;
}

void main() {
  test('the same elbow path starts eccentrically for overhead extensions', () {
    final t = Trial();
    for (int i = -5; i <= 30; i++) {
      final progress = i < 0
          ? 0.0
          : i <= 8
          ? i / 8
          : max(0.0, (26 - i) / 18);
      final p = sample(Lift.extension, false);
      final rad = (160 - 90 * progress) * pi / 180;
      p.joints[15] = (
        x: .4 + .12 * sin(rad),
        y: .12 + .12 * cos(rad),
        wx: 0,
        wy: 0,
        wz: 0,
        score: .98,
      );
      t.frame(p, lift: Lift.extension);
    }
    final row = t.left['rows'].first;
    expect(row['con'], greaterThan(row['ecc']));
    expect(t.left['compare'], isEmpty);
  });
  test('low match confidence and gaps cannot manufacture a cycle', () {
    final t = Trial()..curl();
    for (int i = 0; i < 32; i++) {
      t.frame(motion(110 + 48 * cos(i * pi / 15)), confidence: .6);
    }
    expect(t.left['rows'], hasLength(1));
    t.engine.gap();
    for (int i = 0; i < 32; i++) {
      if (i == 15) t.time += 1000;
      t.frame(motion(110 + 48 * cos(i * pi / 15)));
    }
    expect(t.left['rows'], hasLength(1));
    t.frame(sample(Lift.plank, false), lift: Lift.plank);
    expect(t.report['sides'], isEmpty);
  });
  test(
    'nonoverlapping medians, variation and incomplete tracking coverage',
    () {
      final rows = [
        for (final v in [90, 100, 110, 999, 40, 80, 60])
          <String, dynamic>{'speed': v},
      ];
      expect(compareWindows(rows.take(5).toList(), false), isEmpty);
      final r = compareWindows(rows, false);
      expect(r['speed'], [100, 60]);
      expect(r['variability'][0], closeTo(sqrt(200 / 3), .0001));
      expect(r['flags'], isNull);
    },
  );
  test(
    'slowing, declining excursion and increased variability are distinct',
    () {
      final t = demo();
      expect(t.left['rows'], hasLength(8));
      final p = t.left['compare'];
      for (final key in ['speed', 'range', 'stability']) {
        expect(p[key][1], lessThan(p[key][0]), reason: key);
      }
      for (final key in [
        'con',
        'ecc',
        'hold',
        'variability',
        'rangeCV',
        'flags',
      ]) {
        expect(p[key][1], greaterThan(p[key][0]), reason: key);
      }
      expect(t.report['sides'], hasLength(1));
    },
  );
  test('lifting, lowering and plateau duration stay separate', () {
    final t = Trial()..curl(up: 8, down: 18, hold: 6);
    final row = t.left['rows'].first;
    expect(row['hold'], closeTo(.6, .11));
    expect(row['con'], closeTo(.8, .16));
    expect(row['ecc'], closeTo(1.8, .16));
    expect(loweringFirst(Lift.squat), isTrue);
    expect(loweringFirst(Lift.extension), isTrue);
    expect(loweringFirst(Lift.pull), isFalse);
  });
  test(
    'first automatic cycle recovered, dim frames and gaps break partial reps',
    () {
      final t = Trial()
        ..curl(lift: null)
        ..frame(motion(158));
      expect(t.left['rows'], hasLength(1));
      for (final angle in [140, 110, 80, 60]) {
        t.frame(motion(angle.toDouble()));
      }
      t.frame(motion(60, light: 30));
      for (final angle in [90, 120, 140, 158, 158, 158]) {
        t.frame(motion(angle.toDouble()));
      }
      expect(t.left['rows'], hasLength(1));
      t.engine.gap();
      t.curl();
      expect(t.left['rows'], hasLength(2));
    },
  );
  test('planks compare hold windows and never accumulate paused time', () {
    final t = Trial();
    for (int i = 0; i <= 120; i++) {
      t.frame(sample(Lift.plank, false), lift: Lift.plank);
    }
    t.engine.gap();
    t.time += 5000;
    t.frame(sample(Lift.plank, false), lift: Lift.plank);
    expect(t.left['seconds'], 12);
    expect(t.left['rows'], hasLength(6));
    expect(t.left['compare']['sway'], [0, 0]);
    expect(t.left['compare']['speed'], isNull);
  });
  testWidgets('stored report supports metric changes on a narrow phone', (
    t,
  ) async {
    final data = jsonDecode(jsonEncode(demo().report));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: 300, child: PerformanceReport(data)),
          ),
        ),
      ),
    );
    final k = find.text('Eccentric');
    await t.ensureVisible(k);
    await t.pumpAndSettle();
    await t.tap(k);
    await t.pumpAndSettle();
    expect(find.textContaining('lowering or returning'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
