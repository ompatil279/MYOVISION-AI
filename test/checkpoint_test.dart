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
    'resume saved boundary across cold open and reject duplicate submissions',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      Future<Journal> open() => Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: '${dir.path}/state.db',
        protection: const TestVault(),
      );
      final j = await open();
      const plan = [PlannedSet(Lift.squat, 5), PlannedSet(Lift.plank, 10)];
      await j.startRoutine(plan);
      final initial = j.pending!;
      final e = (lift: Lift.squat, seconds: 21, reps: 4, time: DateTime(2026));
      await j.save(e, expected: initial, restSeconds: 60);
      await expectLater(j.save(e, expected: initial), throwsStateError);
      await j.db.close();
      final k = await open();
      expect(k.entries, hasLength(1));
      expect(k.pending!.done, [4]);
      expect(k.pending!.next.lift, Lift.plank);
      expect(k.pending!.remaining(e.time.millisecondsSinceEpoch + 15000), 45);
      final last = k.pending!;
      await k.save((
        lift: Lift.plank,
        seconds: 10,
        reps: 0,
        time: DateTime.now(),
      ), expected: last);
      expect(k.pending, isNull);
      expect(k.entries, hasLength(2));
      await k.startRoutine(plan);
      await k.clear();
      expect(k.pending, isNull);
      await k.db.close();
    },
  );
  test('invalid checkpoint cannot resume', () {
    expect(Checkpoint.read('bad'), isNull);
    expect(Checkpoint.read('["x","[]",[],0]'), isNull);
  });
}
