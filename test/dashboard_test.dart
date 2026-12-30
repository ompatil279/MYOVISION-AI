import 'package:myovision/data/routine.dart';
import 'package:myovision/vision/captions.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  test('custom order, hidden modules and favourite survive reopen', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<Journal> open() => Journal.open(
      factory: databaseFactoryFfiNoIsolate,
      path: '${dir.path}/layout.db',
      protection: const TestVault(),
    );
    final j = await open();
    await j.saveModules(['Explore', 'unknown', 'Routine', 'Explore']);
    await j.toggleFavourite(Lift.row);
    final day = DateTime(2027, 1, 1);
    await j.scheduleDays({
      day: [const PlannedSet(Lift.squat, 4)],
    });
    await j.coachOptions(language: CaptionLanguage.marathi, less: true);
    await j.db.close();
    final k = await open();
    expect(k.schedule[day]!.single.target, 4);
    expect(k.captions, CaptionLanguage.marathi);
    expect(k.quiet, isTrue);
    expect(k.modules, ['Explore', 'Routine']);
    expect(k.favourites, {Lift.row});
    await k.toggleFavourite(Lift.row);
    expect(k.favourites, isEmpty);
    await k.db.close();
  });
}
