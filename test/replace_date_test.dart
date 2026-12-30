import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/ui/calendar.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  testWidgets(
    'cancel or replace one scheduled date and preserve the following week',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.reset);
      final j = (await t.runAsync(
        () => Journal.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          protection: const TestVault(),
        ),
      ))!;
      addTearDown(() => j.db.close());
      final date = DateTime.now();
      final day = DateTime(date.year, date.month, date.day + 10);
      final other = DateTime(date.year, date.month, date.day + 17);
      const old = [PlannedSet(Lift.squat, 5)];
      j.schedule = {day: old, other: old};
      const draft = [PlannedSet(Lift.curl, 7, restAfter: 90)];
      await t.pumpWidget(MaterialApp(home: ProgramCalendar(j, draft)));
      final menu = find.byTooltip(
        'Session options for ${MaterialLocalizations.of(t.element(find.byType(ProgramCalendar))).formatFullDate(day)}',
      );
      await t.scrollUntilVisible(
        menu,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      for (final choice in ['Cancel', 'Replace date']) {
        await tap(menu);
        await tap(find.text('Replace with draft'));
        expect(j.schedule[day]!.first.lift, Lift.squat);
        await tap(find.text(choice));
      }
      await t.runAsync(() async {
        for (
          var i = 0;
          i < 100 && j.schedule[day]!.first.lift == Lift.squat;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await t.pumpAndSettle();
      expect(PlannedSet.encode(j.schedule[day]!), PlannedSet.encode(draft));
      expect(j.schedule[other]!.first.lift, Lift.squat);
      await tap(menu);
      expect(find.text('Replace with draft'), findsNothing);
    },
  );
}
