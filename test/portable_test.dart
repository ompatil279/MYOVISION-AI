import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/portable.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

class Failing extends TestVault {
  bool fail = false;
  @override
  Future<Uint8List> seal(String context, String data) async {
    if (fail && context.startsWith('report/')) throw StateError('Locked');
    return super.seal(context, data);
  }
}

void main() {
  sqfliteFfiInit();
  late Journal j;
  late Failing vault;
  final lifts = {Lift.squat, Lift.curl};
  setUp(() async {
    vault = Failing();
    j = await Journal.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
      protection: vault,
    );
    addTearDown(j.db.close);
    for (final lift in [Lift.squat, Lift.curl, Lift.curl]) {
      await j.save(
        (lift: lift, reps: 4, seconds: 10, time: DateTime(2026)),
        metrics: {'note': 'private note ${j.entries.length}'},
      );
    }
  });
  test('private backup, duplicate multiplicity and selective merge', () async {
    final copy = await WorkoutArchive.create(j, lifts);
    expect(latin1.decode(copy.file), isNot(contains('private note')));
    final file = await WorkoutArchive.open(copy.file, copy.code);
    expect(await file.preview(j), isEmpty);
    await j.clear();
    expect(await file.preview(j), {Lift.squat: 1, Lift.curl: 2});
    expect(await file.restore(j, {Lift.curl}), 2);
    expect(await file.restore(j, {Lift.curl}), 0);
    expect(await file.restore(j, {}), 0);
    expect(await file.restore(j, lifts), 1);
    final notes = {for (final e in j.entries) (await j.report(e))!['note']};
    expect(notes, {'private note 0', 'private note 1', 'private note 2'});
    expect(await file.preview(j), isEmpty);
  });
  test(
    'keys differ, wrong key, edited ciphertext and future version rejected',
    () async {
      final a = await WorkoutArchive.create(j, {Lift.curl}),
          b = await WorkoutArchive.create(j, {Lift.curl});
      expect(a.code, isNot(b.code));
      expect((await WorkoutArchive.open(a.file, a.code)).length, 2);
      await expectLater(WorkoutArchive.open(b.file, a.code), throwsA(anything));
      b.file[b.file.length - 1] ^= 1;
      await expectLater(WorkoutArchive.open(b.file, b.code), throwsA(anything));
      a.file[15] = 50;
      await expectLater(
        WorkoutArchive.open(a.file, a.code),
        throwsFormatException,
      );
      await expectLater(
        WorkoutArchive.open(Uint8List(1), a.code),
        throwsFormatException,
      );
      expect(j.entries.length, 3);
    },
  );
  test('failed seal rolls back both info and report', () async {
    final a = await WorkoutArchive.create(j, lifts);
    final data = await WorkoutArchive.open(a.file, a.code);
    await j.clear();
    vault.fail = true;
    await expectLater(data.restore(j, lifts), throwsStateError);
    expect(await j.db.query('records'), isEmpty);
  });
}
