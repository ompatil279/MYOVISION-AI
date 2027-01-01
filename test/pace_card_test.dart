import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/pace_card.dart';
import 'package:myovision/data/pace_history.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'pace_history_test.dart' show report;
import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  test(
    'read only matching lift and limit history to eight qualified sets',
    () async {
      final j = await Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      );
      addTearDown(j.db.close);
      for (int i = 1; i <= 11; i++) {
        await j.save((
          lift: i == 11 ? Lift.row : Lift.curl,
          seconds: 20,
          reps: 3,
          time: DateTime(2027, 1, i),
        ), metrics: report(List.filled(3, 3000)));
      }
      final sets = await paceHistory(j, Lift.curl);
      expect(sets.length, 8);
      expect(sets.first.time.day, 10);
      expect(await paceHistory(j, Lift.plank), isEmpty);
    },
  );
  testWidgets('older bar changes the applied pace on a small screen', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 700);
    addTearDown(t.view.reset);
    int pace = 0;
    final entries = [
      for (final ms in [3000, 4000, 5000])
        PaceSet.read(DateTime(2027), report(List.filled(3, ms)))!,
    ];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PaceCard(entries, (n) => pace = n),
          ),
        ),
      ),
    );
    expect(find.textContaining('1.00 s shorter'), findsOneWidget);
    await t.tap(find.text('−1'));
    await t.pumpAndSettle();
    await t.tap(find.text('Use 4 s for practice'));
    await t.pump();
    expect(pace, 4);
  });
}
