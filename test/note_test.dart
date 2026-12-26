import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  test(
    'feedback roundtrip keeps metrics and supports removing private fields',
    () async {
      final j = await Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      );
      addTearDown(() => j.db.close());
      final e = (time: DateTime(2026), lift: Lift.row, reps: 8, seconds: 19);
      await j.save(e, metrics: {'frames': 234, 'plannedTarget': 8});
      await j.annotate(e, '  bench support ', 7);
      expect((await j.report(e))?['note'], 'bench support');
      expect((await j.report(e))?['effort'], 7);
      await expectLater(j.annotate(e, 'bad', 11), throwsArgumentError);
      expect((await j.report(e))?['effort'], 7);
      await j.annotate(e, '', null);
      expect(await j.report(e), {'frames': 234, 'plannedTarget': 8});
      await j.clear();
      await expectLater(j.annotate(e, 'missing', 5), throwsStateError);
    },
  );
}
