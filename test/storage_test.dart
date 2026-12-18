import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/vault.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

class Locked extends Vault {
  @override
  Future<String> open(String context, Object? data) async =>
      throw StateError('locked');
}

void main() {
  test('Populated v2 migration keeps ids, duplicate timestamps and reports across a locked read', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/journal.db';
    final f = databaseFactoryFfiNoIsolate;
    final db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, v) async {
          await db.execute(
            'CREATE TABLE sessions(id INTEGER PRIMARY KEY,lift TEXT,seconds INTEGER,reps INTEGER,stamp INTEGER,metrics TEXT)',
          );
          await db.execute(
            'CREATE TABLE prefs(key TEXT PRIMARY KEY,value TEXT)',
          );
          await db.execute("INSERT INTO prefs VALUES('name','secret-name')");
          for (final id in [7, 9]) {
            await db.rawInsert(
              "INSERT INTO sessions VALUES(?,'curl',20,3,42,?)",
              [id, '{"sample":$id}'],
            );
          }
        },
      ),
    );
    await db.close();
    Future<Journal> read(Vault key) =>
        Journal.open(protection: key, factory: f, path: path);
    final j = await read(const TestVault());
    expect(j.name, 'secret-name');
    expect(j.entries.length, 2);
    for (final e in j.entries) {
      expect((await j.report(e))!['sample'], j.ids[e]);
    }
    expect(
      await j.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE name IN ('sessions','prefs')",
      ),
      isEmpty,
    );
    expect(
      (await j.db.rawQuery("SELECT typeof(value) AS kind FROM settings"))
          .single['kind'],
      'blob',
    );
    await j.db.close();
    await expectLater(read(Locked()), throwsStateError);
    final restored = await read(const TestVault());
    expect(restored.entries.length, 2);
    await restored.db.close();
  });
}
