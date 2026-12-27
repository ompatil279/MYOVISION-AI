import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/recap.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/recap.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('monthly review opens and counts a logged group once', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    final j = (await t.runAsync(() async {
      final j = await Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      );
      await j.save((
        lift: Lift.squat,
        reps: 3,
        seconds: 9,
        time: DateTime.now().subtract(const Duration(seconds: 1)),
      ));
      return j;
    }))!;
    addTearDown(j.db.close);
    await t.pumpWidget(MaterialApp(home: Recap(j)));
    await t.tap(find.text('Month'));
    await t.pumpAndSettle();
    expect(find.text('Monthly review'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Primary muscle days'), 160);
    await t.pumpAndSettle();
    await t.tap(find.text('Primary muscle days'));
    await t.pumpAndSettle();
    expect(find.text('Quadriceps'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  Entry set(int d, {int reps = 4, Lift lift = Lift.curl, int seconds = 20}) =>
      (time: DateTime(2027, 1, d), reps: reps, lift: lift, seconds: seconds);
  test(
    'month comparison respects leap days, cutoffs and unique primary days',
    () {
      Entry row(int month, int d, [int reps = 4]) => (
        time: DateTime(2024, month, d),
        lift: Lift.curl,
        seconds: 20,
        reps: reps,
      );
      final rows = [
        row(1, 31),
        row(2, 1),
        row(2, 29),
        row(3, 1),
        row(3, 1),
        row(3, 2, 0),
        row(3, 4),
      ];
      final m = WeekRecap.month(rows, DateTime(2024, 3, 2));
      expect(m.current, hasLength(3));
      expect(m.frequency, {'Biceps': 1});
      expect(m.previous, [row(2, 1)]);
      final feb = WeekRecap.month(rows, DateTime(2024, 3, 31), offset: 1);
      expect(feb.days, hasLength(29));
      expect(feb.previous, [row(1, 31)]);
      expect(feb.active, 2);
      expect(
        WeekRecap.month(rows, DateTime(2024, 3, 31)).previous,
        hasLength(2),
      );
    },
  );
  test('Friday comparison excludes previous weekend and future entries across years', () {
    final w = WeekRecap([
      set(-3),
      set(-2),
      set(1),
      set(2),
      set(-6),
      set(-5),
      set(-4),
    ], DateTime(2027, 1, 1));
    expect(w.current.length, 3);
    expect(w.previous, [set(-6)]);
    expect(w.date(0), DateTime.utc(2026, 12, 28));
    expect(w.active, 3);
  });
  test('duplicate dates count one day and earlier weeks include Sunday', () {
    final w = WeekRecap(
      [set(3), set(3), set(-4)],
      DateTime(2027, 1, 4),
      offset: 1,
    );
    expect(w.current.length, 2);
    expect(w.active, 1);
    expect(w.previous.length, 1);
  });
  test('records separate holds from reps, skip zero and keep earliest tie', () {
    final b = bestSets([
      set(2),
      set(1),
      set(3, lift: Lift.plank, seconds: 40),
      set(4, lift: Lift.plank),
      set(1, lift: Lift.row, reps: 0),
    ]);
    expect(b.length, 2);
    expect(b[Lift.curl], set(1));
    expect(b[Lift.plank]!.seconds, 40);
  });
}
