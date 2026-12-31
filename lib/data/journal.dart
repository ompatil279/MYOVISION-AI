import '../vision/captions.dart';
import 'routine.dart';

import 'dart:typed_data';

import 'vault.dart';
import '../vision/loading.dart';
import '../vision/twin.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../vision/motion.dart';

typedef Entry = ({Lift lift, int seconds, int reps, DateTime time});

class Journal extends ChangeNotifier {
  Journal._(this.db, this.vault);
  final Vault vault;
  final Database db;
  String name = '';
  ThemeMode theme = ThemeMode.system;
  bool front = false;
  List<Entry> entries = [];
  static const homeModules = [
    'Routine',
    'Favourites',
    'Weekly view',
    'Last exercise',
    'Explore',
    'Recent sets',
  ];
  List<String> modules = homeModules;
  Set<Lift> favourites = const {};
  Future<void> saveModules(Iterable<String> items) async {
    final selected = items.where(homeModules.contains).toSet().toList();
    await _write({'layout': selected.join('|')});
    modules = List.unmodifiable(selected);
    notifyListeners();
  }

  Future<void> toggleFavourite(Lift l) async {
    final next = {...favourites};
    if (!next.remove(l)) next.add(l);
    await _write({'favourites': next.map((e) => e.name).join('|')});
    favourites = Set.unmodifiable(next);
    notifyListeners();
  }

  CaptionLanguage captions = CaptionLanguage.english;
  bool quiet = false;
  Future<void> coachOptions({CaptionLanguage? language, bool? less}) async {
    final lang = language ?? captions;
    final slow = less ?? quiet;
    await _write({'captions': lang.name, 'quiet': slow.toString()});
    captions = lang;
    quiet = slow;
    notifyListeners();
  }

  Schedule schedule = const {};
  Future<void> scheduleDays(Schedule next) async {
    final encoded = CalendarPlan.encode(next);
    await _write({'calendar': encoded});
    schedule = CalendarPlan.read(encoded);
    notifyListeners();
  }

  final _savingPlans = <String>{};
  final _planFields = <String, String>{};
  final _plans = <String, List<PlannedSet>>{};
  Map<String, List<PlannedSet>> get plans => Map.unmodifiable(_plans);
  static const _prefix = 'plan/';
  Future<void> storePlan(String name, List<PlannedSet> steps) async {
    final key = name.trim();
    if (key.isEmpty || key.characters.length > 40 || steps.isEmpty) {
      throw ArgumentError('Invalid plan');
    }
    final copy = List<PlannedSet>.unmodifiable(steps);
    if (_plans.containsKey(key) || !_savingPlans.add(key)) {
      throw ArgumentError('Name already exists');
    }
    try {
      final field = '$_prefix${DateTime.now().microsecondsSinceEpoch}';
      final value = await vault.seal(
        'pref/$field',
        jsonEncode([key, PlannedSet.encode(copy)]),
      );
      await db.insert('settings', {
        'key': field,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      _planFields[key] = field;
      _plans[key] = copy;
    } finally {
      _savingPlans.remove(key);
    }
    notifyListeners();
  }

  Future<void> deletePlan(String key) async {
    await db.delete('settings', where: 'key=?', whereArgs: [_planFields[key]]);
    _planFields.remove(key);
    _plans.remove(key);
    notifyListeners();
  }

  List<PlannedSet> routine = const [];
  Future<void> saveRoutine(List<PlannedSet> steps) async {
    final copy = List<PlannedSet>.unmodifiable(steps);
    await _write({'routine': PlannedSet.encode(copy)});
    routine = copy;
    notifyListeners();
  }

  final ids = <Entry, int>{};
  double? height, weight, resistance;
  Twin twin = Twin.standard;
  Future<void> saveTwin(Twin value) async {
    await _write({'twin': jsonEncode(value.encode())});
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
    await _write({
      'height': cm?.toString() ?? '',
      'weight': kg?.toString() ?? '',
      'resistance': load?.toString() ?? '',
      'equipment': equipment.name,
    });
    setup = equipment;
    plane = aligned && equipment == Setup.pair;
    height = cm;
    weight = kg;
    resistance = load;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> report(Entry e) async {
    final id = ids[e];
    if (id == null) return null;
    final rows = await db.query(
      'records',
      columns: ['report'],
      where: 'id=?',
      whereArgs: [id],
    );
    if (rows.isEmpty || rows.first['report'] == null) return null;
    return jsonDecode(await vault.open('report/$id', rows.first['report']))
        as Map<String, dynamic>;
  }

  Future<void> annotate(Entry entry, String note, int? effort) async {
    final id = ids[entry];
    if (id == null) throw StateError('Set unavailable');
    if (note.length > 600 || (effort != null && (effort < 1 || effort > 10))) {
      throw ArgumentError('Invalid set feedback');
    }
    await db.transaction((tx) async {
      final rows = await tx.query(
        'records',
        columns: ['report'],
        where: 'id=?',
        whereArgs: [id],
      );
      if (rows.isEmpty || rows.single['report'] == null) {
        throw StateError('No report');
      }
      final key = 'report/$id';
      final data = jsonDecode(
        await vault.open(key, rows.single['report']),
      ) as Map<String, dynamic>;
      data.remove('note');
      data.remove('effort');
      if (note.trim().isNotEmpty) data['note'] = note.trim();
      if (effort != null) data['effort'] = effort;
      await tx.update(
        'records',
        {'report': await vault.seal(key, jsonEncode(data))},
        where: 'id=?',
        whereArgs: [id],
      );
    });
    notifyListeners();
  }

  static Future<void> create(Database db) async {
    await db.execute(
      'CREATE TABLE records(id INTEGER PRIMARY KEY AUTOINCREMENT, info BLOB NOT NULL, report BLOB)',
    );
    await db.execute(
      'CREATE TABLE settings(key TEXT PRIMARY KEY, value BLOB NOT NULL)',
    );
  }

  static Future<void> insert(
    DatabaseExecutor db,
    Vault vault,
    Map<String, Object?> row,
  ) async {
    final id = await db.insert('records', {
      'id': row['id'],
      'info': Uint8List(0),
    });
    final info = jsonEncode([
      row['lift'],
      row['seconds'],
      row['reps'],
      row['stamp'],
    ]);
    await db.update(
      'records',
      {
        'info': await vault.seal('info/$id', info),
        if (row['metrics'] != null)
          'report': await vault.seal('report/$id', row['metrics'] as String),
      },
      where: 'id=?',
      whereArgs: [id],
    );
  }

  static Future<Journal> open({
    DatabaseFactory? factory,
    String? path,
    Vault? protection,
  }) async {
    final vault = protection ?? const Vault();
    final db = await (factory ?? databaseFactory).openDatabase(
      path ?? '${await getDatabasesPath()}/journal.db',
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: (db) async {
          await db.rawQuery('PRAGMA secure_delete=ON');
        },
        onCreate: (db, _) => create(db),
        onUpgrade: (db, from, to) async {
          await create(db);
          // Keep the whole migration in sqflite's upgrade transaction. One report per read.
          for (final row in await db.query(
            'sessions',
            columns: ['id'],
            orderBy: 'id',
          )) {
            final item = (await db.query(
              'sessions',
              where: 'id=?',
              whereArgs: [row['id']],
            )).single;
            await insert(db, vault, item);
          }
          for (final row in await db.query('prefs')) {
            final k = row['key'] as String;
            await db.insert('settings', {
              'key': k,
              'value': await vault.seal('pref/$k', row['value'] as String),
            });
          }
          await db.execute('DROP TABLE sessions');
          await db.execute('DROP TABLE prefs');
        },
      ),
    );
    try {
      final j = Journal._(db, vault);
      final p = <String, String>{};
      for (final row in await db.query('settings')) {
        final k = row['key'] as String;
        p[k] = await vault.open('pref/$k', row['value']);
      }
      if (p['layout'] != null) {
        j.modules = p['layout']!
            .split('|')
            .where(homeModules.contains)
            .toSet()
            .toList();
      }
      final keys = (p['favourites'] ?? '').split('|');
      j.favourites = Lift.values.where((l) => keys.contains(l.name)).toSet();
      j.captions =
          CaptionLanguage.values
              .where((e) => e.name == p['captions'])
              .firstOrNull ??
          CaptionLanguage.english;
      j.quiet = p['quiet'] == 'true';
      j.schedule = CalendarPlan.read(p['calendar']);
      j.pending = Checkpoint.read(p['checkpoint']);
      j.routine = PlannedSet.decode(p['routine']);
      for (final entry in p.entries.where((e) => e.key.startsWith(_prefix))) {
        try {
          if (jsonDecode(entry.value) case [String name, String encoded]) {
            final plan = PlannedSet.decode(encoded);
            if (plan.isNotEmpty && PlannedSet.encode(plan) == encoded) {
              j._plans[name] = plan;
              j._planFields[name] = entry.key;
            }
          }
        } on FormatException {
          continue;
        }
      }
      if (p['twin'] != null) j.twin = Twin.read(jsonDecode(p['twin']!));
      j.setup =
          Setup.values.where((e) => e.name == p['equipment']).firstOrNull ??
          Setup.unknown;
      j.height = double.tryParse(p['height'] ?? '');
      j.weight = double.tryParse(p['weight'] ?? '');
      j.resistance = double.tryParse(p['resistance'] ?? '');
      j.name = p['name'] ?? '';
      j.front = p['front'] == 'true';
      j.theme =
          ThemeMode.values.where((e) => e.name == p['theme']).firstOrNull ??
          ThemeMode.system;
      await j.reload();
      return j;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  Future<void> _write(Map<String, String> values) async {
    final batch = db.batch();
    for (final e in values.entries) {
      batch.insert('settings', {
        'key': e.key,
        'value': await vault.seal('pref/${e.key}', e.value),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> preferences({
    String? user,
    ThemeMode? mode,
    bool? selfie,
  }) async {
    await _write({
      'name': ?user,
      'theme': ?mode?.name,
      'front': ?selfie?.toString(),
    });
    name = user ?? name;
    theme = mode ?? theme;
    front = selfie ?? front;
    notifyListeners();
  }

  Checkpoint? pending;
  Future<void> startRoutine(List<PlannedSet> plan) async {
    if (plan.isEmpty) throw ArgumentError('Empty routine');
    final c = Checkpoint(
      DateTime.now().microsecondsSinceEpoch.toString(),
      plan,
      [],
      0,
    );
    await _write({'checkpoint': c.encode()});
    pending = c;
    notifyListeners();
  }

  Future<Checkpoint> updateRest(Checkpoint expected, int deadline) async {
    if (deadline < 0 || expected.done.isEmpty) {
      throw ArgumentError('Invalid rest');
    }
    final updated = Checkpoint(
      expected.id,
      expected.plan,
      expected.done,
      deadline,
    );
    await db.transaction((txn) async {
      final rows = await txn.query(
        'settings',
        where: 'key=?',
        whereArgs: ['checkpoint'],
      );
      if (rows.isEmpty ||
          await vault.open('pref/checkpoint', rows.single['value']) !=
              expected.encode()) {
        throw StateError('Stale routine');
      }
      await txn.update(
        'settings',
        {'value': await vault.seal('pref/checkpoint', updated.encode())},
        where: 'key=?',
        whereArgs: ['checkpoint'],
      );
    });
    if (pending?.encode() == expected.encode()) {
      pending = updated;
      notifyListeners();
    }
    return updated;
  }

  Future<void> endRoutine(String id) async {
    if (pending?.id != id) return;
    await _write({'checkpoint': ''});
    pending = null;
    notifyListeners();
  }

  Future<void> save(
    Entry e, {
    Map<String, dynamic>? metrics,
    Checkpoint? expected,
    int restSeconds = 0,
  }) async {
    Checkpoint? next;
    await db.transaction((txn) async {
      if (expected != null) {
        final stored = await txn.query(
          'settings',
          where: 'key=?',
          whereArgs: ['checkpoint'],
        );
        if (stored.isEmpty ||
            await vault.open('pref/checkpoint', stored.single['value']) !=
                expected.encode() ||
            expected.next.lift != e.lift) {
          throw StateError('Stale routine');
        }
        final done = [...expected.done, e.lift.timed ? e.seconds : e.reps];
        if (done.length < expected.plan.length) {
          next = Checkpoint(
            expected.id,
            expected.plan,
            done,
            e.time.millisecondsSinceEpoch + restSeconds * 1000,
          );
        }
        await txn.update(
          'settings',
          {'value': await vault.seal('pref/checkpoint', next?.encode() ?? '')},
          where: 'key=?',
          whereArgs: ['checkpoint'],
        );
      }
      await insert(txn, vault, {
        'lift': e.lift.name,
        'seconds': e.seconds,
        'reps': e.reps,
        'stamp': e.time.millisecondsSinceEpoch,
        'metrics': metrics == null ? null : jsonEncode(metrics),
      });
    });
    if (expected != null) pending = next;
    await reload();
  }

  Future<void> clear() async {
    await db.transaction((txn) async {
      await txn.delete('records');
      await txn.delete('settings', where: 'key=?', whereArgs: ['checkpoint']);
    });
    pending = null;
    await reload();
  }

  Future<void> reload() async {
    final rows = await db.query(
      'records',
      columns: ['id', 'info'],
      orderBy: 'id DESC',
    );
    final next = <Entry, int>{};
    for (final r in rows) {
      final id = r['id'] as int;
      final fields =
          jsonDecode(await vault.open('info/$id', r['info'])) as List;
      var time = DateTime.fromMillisecondsSinceEpoch(fields[3] as int);
      Entry entry() => (
        lift: Lift.values.byName(fields[0]),
        seconds: fields[1] as int,
        reps: fields[2] as int,
        time: time,
      );
      while (next.containsKey(entry())) {
        time = time.subtract(const Duration(microseconds: 1));
      }
      next[entry()] = id;
    }
    ids
      ..clear()
      ..addAll(next);
    entries = next.keys.toList()..sort((a, b) => b.time.compareTo(a.time));
    notifyListeners();
  }
}
