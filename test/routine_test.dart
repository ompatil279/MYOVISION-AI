import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/ui/planner.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  test(
    'repeat groups local days and preserves order without zero rep sets',
    () {
      final days = trainingDays([
        (
          lift: Lift.plank,
          time: DateTime(2026, 12, 4, 10),
          seconds: 33,
          reps: 0,
        ),
        (
          lift: Lift.squat,
          time: DateTime(2026, 12, 4, 9),
          seconds: 44,
          reps: 9,
        ),
        (lift: Lift.curl, time: DateTime(2026, 12, 5), seconds: 7, reps: 0),
        (lift: Lift.row, time: DateTime(2026, 12, 3), seconds: 40, reps: 7),
      ]);
      expect(days.length, 2);
      expect(days.values.first.map((s) => s.target), [9, 33]);
    },
  );
  test('routine reopens in saved order independently of history', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<Journal> open() => Journal.open(
      factory: databaseFactoryFfiNoIsolate,
      path: '${dir.path}/routine.db',
      protection: const TestVault(),
    );
    final j = await open();
    final data = [
      const PlannedSet(Lift.plank, 45),
      const PlannedSet(Lift.row, 8),
    ];
    await j.saveRoutine(data);
    data.clear();
    await j.clear();
    await j.db.close();
    final reopened = await open();
    expect(reopened.routine.map((s) => s.description), [
      'Plank · 45 s',
      'Bent-over row · 8 reps',
    ]);
    await reopened.saveRoutine([]);
    expect(reopened.routine, isEmpty);
    await reopened.db.close();
  });
  test('unknown exercises and bad targets are never launched', () {
    expect(PlannedSet.decode('[["gone",4],["row",0],["curl",1000]]'), isEmpty);
    expect(
      () => PlannedSet.encode([const PlannedSet(Lift.calf, -1)]),
      throwsArgumentError,
    );
    expect(PlannedSet.decode('bad'), isEmpty);
  });
  testWidgets('create and duplicate a set on a small phone', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    final j = (await t.runAsync(
      () => Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      ),
    ))!;
    addTearDown(() => j.db.close());
    await t.pumpWidget(MaterialApp(home: Planner(j)));
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('Add set');
    await t.enterText(find.byType(TextField), '8');
    await t.pumpAndSettle();
    await t.tap(find.text('Workout default').first);
    await t.pumpAndSettle();
    await tap('90 seconds');
    await tap('Confirm set');
    await t.tap(find.byTooltip('Set 1 actions'));
    await t.pumpAndSettle();
    await tap('Duplicate');
    await t.drag(find.byType(ListView).first, const Offset(0, -220));
    await t.pumpAndSettle();
    expect(find.text('Squat · 8 reps'), findsNWidgets(2));
    expect(find.textContaining('Then rest 90 s'), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, 400));
    await t.pumpAndSettle();
    await tap('Suggest a routine');
    await tap('Lighter');
    await t.ensureVisible(find.text('Replace draft'));
    await t.pumpAndSettle();
    await tap('Replace draft');
    expect(find.text('3 planned sets'), findsOneWidget);
    expect(j.routine, isEmpty);
    await tap('Undo');
    expect(find.text('2 planned sets'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
