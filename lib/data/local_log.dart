import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'journal.dart';

enum Book { practice, definitions, programs, training }

extension LocalLog on Journal {
  Future<List<Map<String, dynamic>>> readBook(
    Book book, [
    DatabaseExecutor? tx,
  ]) async {
    final k = 'phase4.${book.name}';
    final row = await (tx ?? db).query(
      'settings',
      where: 'key=?',
      whereArgs: [k],
    );
    if (row.isEmpty) return [];
    return (jsonDecode(
      await vault.open('pref/$k', row.single['value']),
    ) as List).cast<Map<String, dynamic>>();
  }

  Future<void> amend(
    Book book,
    void Function(List<Map<String, dynamic>>) update,
  ) => db.transaction((tx) async {
    final rows = await readBook(book, tx);
    update(rows);
    final text = jsonEncode(rows);
    if (utf8.encode(text).length > 900000) {
      throw StateError('Local log is full');
    }
    final k = 'phase4.${book.name}';
    await tx.insert('settings', {
      'key': k,
      'value': await vault.seal('pref/$k', text),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });
}
