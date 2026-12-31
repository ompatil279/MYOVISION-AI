import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  test(
    'named copies survive reopen, reject duplicates and delete independently',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      Future<Journal> open() => Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: '${dir.path}/data.db',
        protection: const TestVault(),
      );
      final j = await open();
      final sets = [const PlannedSet(Lift.curl, 8, restAfter: 90)];
      await j.saveRoutine(sets);
      await j.storePlan(' Pull ', sets);
      sets.add(const PlannedSet(Lift.plank, 25));
      await j.storePlan('Core', sets);
      await expectLater(j.storePlan('Pull', sets), throwsArgumentError);
      await expectLater(j.storePlan(' ', sets), throwsArgumentError);
      expect(
        (await j.db.query('settings', columns: ['key'])).toString(),
        isNot(contains('Pull')),
      );
      await j.db.close();
      final k = await open();
      expect(k.plans['Pull']!.single.restAfter, 90);
      expect(k.plans['Core']!.length, 2);
      await k.deletePlan('Pull');
      await k.db.close();
      final m = await open();
      expect(m.plans.keys, ['Core']);
      expect(m.routine.single.target, 8);
      await m.db.close();
    },
  );
}
