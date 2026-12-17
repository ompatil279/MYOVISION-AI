import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../vision/motion.dart';

typedef Entry = ({Lift lift, int seconds, int reps, DateTime time});

class Journal extends ChangeNotifier {
  Journal._(this.db);
  final Database db;
  String name = '';
  ThemeMode theme = ThemeMode.system;
  bool front = false;
  List<Entry> entries = [];
  static Future<Journal> open({DatabaseFactory? factory, String? path}) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path ?? '${await getDatabasesPath()}/journal.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          await db.execute(
            'CREATE TABLE sessions(id INTEGER PRIMARY KEY, lift TEXT NOT NULL, seconds INTEGER NOT NULL, reps INTEGER NOT NULL, stamp INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE prefs(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
      ),
    );
    final j = Journal._(db);
    final p = {
      for (final row in await db.query('prefs')) row['key']: row['value'],
    };
    j.name = p['name'] as String? ?? '';
    j.front = p['front'] == 'true';
    j.theme = ThemeMode.values.byName(p['theme'] as String? ?? 'system');
    await j.reload();
    return j;
  }

  Future<void> preferences({
    String? user,
    ThemeMode? mode,
    bool? selfie,
  }) async {
    final values = {
      'name': ?user,
      'theme': ?mode?.name,
      'front': ?selfie?.toString(),
    };
    final batch = db.batch();
    values.forEach(
      (k, v) => batch.insert('prefs', {
        'key': k,
        'value': v,
      }, conflictAlgorithm: ConflictAlgorithm.replace),
    );
    await batch.commit(noResult: true);
    name = user ?? name;
    theme = mode ?? theme;
    front = selfie ?? front;
    notifyListeners();
  }

  Future<void> save(Entry e) async {
    await db.insert('sessions', {
      'lift': e.lift.name,
      'seconds': e.seconds,
      'reps': e.reps,
      'stamp': e.time.millisecondsSinceEpoch,
    });
    await reload();
  }

  Future<void> clear() async {
    await db.delete('sessions');
    await reload();
  }

  Future<void> reload() async {
    entries = [
      for (final row in await db.query(
        'sessions',
        orderBy: 'stamp DESC, id DESC',
      ))
        (
          lift: Lift.values.byName(row['lift'] as String),
          seconds: row['seconds'] as int,
          reps: row['reps'] as int,
          time: DateTime.fromMillisecondsSinceEpoch(row['stamp'] as int),
        ),
    ];
    notifyListeners();
  }
}
