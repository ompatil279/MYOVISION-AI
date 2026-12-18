import 'test_vault.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/analytics.dart';
import 'package:myovision/ui/analytics.dart';
import 'package:myovision/vision/motion.dart';
import 'package:myovision/vision/recognition.dart';

import 'coach_test.dart' show motion;

final today = DateTime(2026, 12, 18, 10);
Map<String, dynamic> fixture(int i) => {
  'workout': 'group-${i ~/ 2}',
  'difference': {'Shoulder': 9 + i * 2},
  'consistency': 91 - i * 2,
  'stability': {'score': 93 - i * 2},
  'performance': {
    'sides': [
      {
        'side': 'Left',
        'rows': [
          {
            'range': 78 - i,
            'speed': 68 - i,
            'flags': 12 + i * 2,
            'con': 1.1,
            'ecc': 1.2,
            'hold': .2,
          },
        ],
      },
    ],
  },
  'loading': {
    'seconds': 20.5,
    'groups': [
      ['Middle deltoid', 'primary', 78 - i, 90, 'Low'],
      ['Supraspinatus', 'secondary', 58, 73, 'Low'],
      ['Upper trapezius', 'secondary', 48, 53, 'Low'],
      ['Rotator cuff', 'stabiliser', 25, 32, 'Low'],
      ['Obliques', 'stabiliser', 19, 22, 'Low'],
    ],
  },
  'repMetrics': {
    '1': {'duration': 2.75, 'speed': 57, 'range': 78},
  },
  'heat': {
    'clips': {
      for (int r = 2; r <= 8; r++)
        '$r': [
          for (int f = 0; f <= 24; f++)
            [
              f * 100,
              [],
              {
                'Middle deltoid': [68 + r, 71 + r],
              },
            ],
        ],
    },
  },
};
Entry entry(int i) => (
  time: today.subtract(Duration(days: i ~/ 2 * 3, minutes: i * 2)),
  lift: Lift.lateral,
  reps: [12, 10, 11, 8, 9, 10, 7, 8, 6, 7][i],
  seconds: 32 + i,
);
List<SetSummary> example() => [
  for (int i = 0; i < 10; i++) SetSummary.read(10 - i, entry(i), fixture(i)),
];

void main() {
  sqfliteFfiInit();
  test('totals, windows, workout IDs, cycles and rep data are independent', () {
    final data = example();
    expect(aggregate('all', data).values['sets'], 10);
    expect(aggregate('all', data).values['reps'], 88);
    expect(aggregate('all', data).values['loaded'], 205);
    expect(activity(data, today, 28).where((v) => v), hasLength(5));
    expect(comparisons(data, CompareBy.workout), hasLength(5));
    expect(comparisons(data, CompareBy.exercise), hasLength(1));
    expect(comparisons(data, CompareBy.cycle), hasLength(10));
    expect(data.first.values['form'], 88);
    expect(data.first.values['symmetry'], 95);
    expect(data.first.repetitions.first.values['range'], 78);
    expect(data.first.repetitions[1].values['loaded'], closeTo(2.4, .001));
    expect(data.first.repetitions[1].values['demand'], 73);
  });
  test('legacy entries preserve missing values and never merge by day', () {
    final older = [
      for (int i = 0; i < 2; i++) SetSummary.read(i, entry(i), {}),
    ];
    expect(comparisons(older, CompareBy.workout), hasLength(2));
    expect(aggregate('old', older).values['form'], isNull);
    expect(older.first.values['loaded'], isNull);
    expect(older.first.values['symmetry'], isNull);
  });
  test('counter saves angular details for qualified movement', () {
    final e = ExerciseEngine(Lift.curl);
    int ms = 0;
    for (final a in [160, 160, 155, 130, 100, 75, 70, 80, 110, 135, 158, 160]) {
      e.update(motion(a.toDouble()), ms += 100);
    }
    expect(e.reps, 1);
    expect(e.details[Lift.curl]!['1']!['range'], closeTo(90, .01));
  });
  test(
    'SQLite persistence and CSV export preserve set relationships',
    () async {
      final temp = Directory.systemTemp.createTempSync();
      addTearDown(() => temp.deleteSync(recursive: true));
      Future<Journal> open() => Journal.open(
        protection: const TestVault(),
        factory: databaseFactoryFfiNoIsolate,
        path: '${temp.path}/journal.db',
      );
      final j = await open();
      for (int i = 0; i < 3; i++) {
        await j.save(entry(i), metrics: fixture(i));
      }
      await j.db.close();
      final db = await open();
      final data = await readAnalytics(db);
      expect(comparisons(data, CompareBy.workout), hasLength(2));
      final csv = analyticsCsv(data);
      expect(csv, contains('"set_muscle"'));
      expect(csv, contains('"clip"'));
      expect(csv, contains('"cycle"'));
      expect(csv, isNot(contains('repMetrics')));
      expect(
        const LineSplitter()
            .convert(csv)
            .every((r) => r.split(',').length == measures.length + 8),
        isTrue,
      );
      await db.clear();
      expect(await readAnalytics(db), isEmpty);
      await db.db.close();
    },
  );
  testWidgets('phone dashboard chart selection, CSV and timeline controls', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const ch = MethodChannel('myovision/reports');
    String? output;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ch, (call) async {
      output = call.arguments;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(ch, null));
    await t.pumpWidget(MaterialApp(home: Dashboard(example(), today)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Bar chart'));
    await t.pumpAndSettle();
    await t.tap(find.byType(HistoryGraph));
    await t.pumpAndSettle();
    await t.tap(find.text('CSV'));
    await t.pumpAndSettle();
    expect(output, contains('Middle deltoid'));
    expect(t.takeException(), isNull);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ComparePanel(example())),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Rep'));
    await t.pumpAndSettle();
    expect(find.textContaining('Rep speed'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
