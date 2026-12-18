import '../vision/loading.dart';
import '../vision/twin.dart';

import 'dart:convert';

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
  final ids = <Entry, int>{};
  double? height, weight, resistance;
  Twin twin = Twin.standard;
  Future<void> saveTwin(Twin value) async {
    await db.insert('prefs', {
      'key': 'twin',
      'value': jsonEncode(value.encode()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    twin = value;
    notifyListeners();
  }

  Setup setup = Setup.unknown;
  bool plane = false;
  Future<void> measurements(
    double? cm,
    double? kg,
    double? load, {
    Setup equipment = Setup.unknown,
    bool aligned = false,
  }) async {
    final b = db.batch();
    for (final e in {'height': cm, 'weight': kg, 'resistance': load}.entries) {
      b.insert('prefs', {
        'key': e.key,
        'value': e.value?.toString() ?? '',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    b.insert('prefs', {
      'key': 'equipment',
      'value': equipment.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await b.commit(noResult: true);
    setup = equipment;
    plane = aligned && equipment == Setup.pair;
    height = cm;
    weight = kg;
    resistance = load;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> report(Entry e) async {
    final rows = await db.query(
      'sessions',
      columns: ['metrics'],
      where: 'id=?',
      whereArgs: [ids[e]],
    );
    final raw = rows.isEmpty ? null : rows.first['metrics'] as String?;
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Journal> open({DatabaseFactory? factory, String? path}) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path ?? '${await getDatabasesPath()}/journal.db',
      options: OpenDatabaseOptions(
        version: 2,
        onUpgrade: (db, from, to) async {
          if (from < 2) {
            await db.execute('ALTER TABLE sessions ADD COLUMN metrics TEXT');
          }
        },
        onCreate: (db, v) async {
          await db.execute(
            'CREATE TABLE sessions(id INTEGER PRIMARY KEY, lift TEXT NOT NULL, seconds INTEGER NOT NULL, reps INTEGER NOT NULL, stamp INTEGER NOT NULL, metrics TEXT)',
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
    if (p['twin'] is String) {
      j.twin = Twin.read(jsonDecode(p['twin'] as String));
    }
    j.setup = Setup.values.firstWhere(
      (e) => e.name == p['equipment'],
      orElse: () => Setup.unknown,
    );
    j.height = double.tryParse(p['height'] as String? ?? '');
    j.weight = double.tryParse(p['weight'] as String? ?? '');
    j.resistance = double.tryParse(p['resistance'] as String? ?? '');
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

  Future<void> save(Entry e, {Map<String, dynamic>? metrics}) async {
    await db.insert('sessions', {
      'lift': e.lift.name,
      'metrics': metrics == null ? null : jsonEncode(metrics),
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
    final rows = await db.query(
      'sessions',
      columns: ['id', 'lift', 'seconds', 'reps', 'stamp'],
      orderBy: 'stamp DESC, id DESC',
    );
    ids.clear();
    entries = rows.map((row) {
      final entry = (
        lift: Lift.values.byName(row['lift'] as String),
        seconds: row['seconds'] as int,
        reps: row['reps'] as int,
        time: DateTime.fromMillisecondsSinceEpoch(row['stamp'] as int),
      );
      ids[entry] = row['id'] as int;
      return entry;
    }).toList();
    notifyListeners();
  }
}
