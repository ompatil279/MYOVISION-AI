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
  testWidgets(
    'append a saved copy to the draft and undo without altering storage',
    (t) async {
      final j = (await t.runAsync(
        () => Journal.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          protection: const TestVault(),
        ),
      ))!;
      addTearDown(j.db.close);
      await t.runAsync(
        () => j.storePlan('Leg day', [
          const PlannedSet(Lift.squat, 8, restAfter: 90),
        ]),
      );
      await t.pumpWidget(
        MaterialApp(
          home: Planner(j, initial: const [PlannedSet(Lift.curl, 6)]),
        ),
      );
      Future<void> tap(String name) async {
        final f = find.text(name);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Saved routines');
      await tap('Leg day');
      await tap('Append sets');
      expect(find.text('2 planned sets'), findsOneWidget);
      await tap('Undo');
      expect(find.text('1 planned set'), findsOneWidget);
      await t.tap(find.byTooltip('Set 1 actions'));
      await t.pumpAndSettle();
      await tap('Build a circuit');
      await tap('3');
      await tap('90s');
      await tap('Apply circuit');
      expect(find.text('3 planned sets'), findsOneWidget);
      expect(find.textContaining('Then rest 90 s'), findsWidgets);
      await tap('Undo');
      expect(find.text('1 planned set'), findsOneWidget);
      expect(j.routine, isEmpty);
      expect(j.plans['Leg day']!.single.restAfter, 90);
      await tap('Saved routines');
      await tap('Leg day');
      await t.tap(find.byTooltip('Delete Leg day'));
      await t.pumpAndSettle();
      await tap('Cancel');
      expect(j.plans.length, 1);
    },
  );
}
