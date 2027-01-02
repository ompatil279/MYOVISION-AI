import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import '../vision/motion.dart';
import 'journal.dart';

const maxArchiveBytes = 16 * 1024 * 1024;
const _header = 'MYOVISION/sets/1\n';

typedef _Record = ({Entry entry, String? report});
typedef _Identity = (Lift, int, int, int);

_Identity _identity(Entry e) =>
    (e.lift, e.seconds, e.reps, e.time.millisecondsSinceEpoch);

/// Preserve the multiplicity of distinct records sharing a millisecond.
/// IDs are local and must never be copied to a different database.
List<_Record> _missing(List<_Record> source, Iterable<Entry> existing) {
  final counts = <_Identity, int>{};
  for (final e in existing) {
    counts.update(_identity(e), (n) => n + 1, ifAbsent: () => 1);
  }
  return source.where((r) {
    final k = _identity(r.entry);
    final n = counts[k] ?? 0;
    if (n == 0) return true;
    counts[k] = n - 1;
    return false;
  }).toList();
}

Entry _entry(Object? row) {
  if (row case [String name, int seconds, int reps, int time]) {
    if (seconds >= 0 &&
        seconds <= 86400 &&
        reps >= 0 &&
        reps <= 100000 &&
        time >= 0 &&
        time <= 253402300799999) {
      return (
        lift: Lift.values.byName(name),
        seconds: seconds,
        reps: reps,
        time: DateTime.fromMillisecondsSinceEpoch(time),
      );
    }
  }
  throw const FormatException('Invalid workout');
}

Future<List<_Record>> _snapshot(
  Journal j,
  DatabaseExecutor tx, {
  bool reports = false,
  Set<Lift>? filter,
}) async {
  final items = <_Record>[];
  int size = 0;
  final rows = await tx.query(
    'records',
    columns: ['id', 'info'],
    orderBy: 'id ASC',
  );
  for (final r in rows) {
    final id = r['id'];
    final info = await j.vault.open('info/$id', r['info']);
    final entry = _entry(jsonDecode(info));
    if (filter != null && !filter.contains(entry.lift)) continue;
    String? report;
    if (reports) {
      final raw = (await tx.query(
        'records',
        columns: ['report'],
        where: 'id=?',
        whereArgs: [id],
      )).single['report'];
      if (raw != null) {
        report = await j.vault.open('report/$id', raw);
        if (jsonDecode(report) is! Map) {
          throw const FormatException('Invalid report');
        }
      }
      size += info.length + utf8.encode(report ?? '').length + 8;
      if (size > maxArchiveBytes || items.length >= 10000) {
        throw const ArchiveTooLarge();
      }
    }
    items.add((entry: entry, report: report));
  }
  return items;
}

class ArchiveTooLarge implements Exception {
  const ArchiveTooLarge();
}

class WorkoutArchive {
  WorkoutArchive._(this._rows);
  final List<_Record> _rows;

  int get length => _rows.length;
  Future<Map<Lift, int>> preview(Journal j) async {
    final existing = await j.db.transaction((tx) => _snapshot(j, tx));
    final map = <Lift, int>{};
    for (final item in _missing(_rows, existing.map((r) => r.entry))) {
      map.update(item.entry.lift, (n) => n + 1, ifAbsent: () => 1);
    }
    return map;
  }

  static Future<({Uint8List file, String code})> create(
    Journal j,
    Set<Lift> filter,
  ) async {
    final rows = await j.db.transaction(
      (tx) => _snapshot(j, tx, reports: true, filter: filter),
    );
    if (rows.isEmpty) throw StateError('No matching entries');
    return Isolate.run(() => _seal(rows));
  }

  static Future<({Uint8List file, String code})> _seal(
    List<_Record> rows,
  ) async {
    final data = utf8.encode(
      jsonEncode([
        for (final r in rows)
          [
            r.entry.lift.name,
            r.entry.seconds,
            r.entry.reps,
            r.entry.time.millisecondsSinceEpoch,
            if (r.report == null) null else jsonDecode(r.report!),
          ],
      ]),
    );
    final header = ascii.encode(_header);
    if (data.length + header.length + 28 > maxArchiveBytes) {
      throw const ArchiveTooLarge();
    }
    final cipher = AesGcm.with256bits();
    final key = await cipher.newSecretKey();
    final box = await cipher.encrypt(data, secretKey: key, aad: header);
    final file =
        (BytesBuilder(copy: false)
              ..add(header)
              ..add(box.concatenation()))
            .takeBytes();
    return (file: file, code: base64Url.encode(await key.extractBytes()));
  }

  static Future<WorkoutArchive> open(Uint8List file, String code) {
    if (file.length > maxArchiveBytes ||
        file.length <= _header.length + 28 ||
        code.length > 64) {
      return Future.error(const FormatException('Invalid size'));
    }
    return Isolate.run(() => _read(file, code.trim()));
  }

  static Future<WorkoutArchive> _read(Uint8List bytes, String code) async {
    final aad = bytes.sublist(0, _header.length);
    if (ascii.decode(aad) != _header) {
      throw const FormatException('Unsupported version');
    }
    final key = base64Url.decode(code);
    if (key.length != 32) throw const FormatException('Invalid key');
    final cipher = AesGcm.with256bits();
    final box = SecretBox.fromConcatenation(
      Uint8List.sublistView(bytes, aad.length),
      nonceLength: cipher.nonceLength,
      macLength: cipher.macAlgorithm.macLength,
    );
    final data = await cipher.decrypt(box, secretKey: SecretKey(key), aad: aad);
    final rows = jsonDecode(utf8.decode(data));
    if (rows is! List || rows.isEmpty || rows.length > 10000) {
      throw const FormatException('Invalid record count');
    }
    final checked = <_Record>[];
    for (final r in rows) {
      if (r is! List || r.length != 5 || (r.last != null && r.last is! Map)) {
        throw const FormatException('Invalid record');
      }
      final report = r.last as Map?;
      if (report != null) {
        if (report['signals'] != null && report['signals'] is! Map ||
            report['events'] != null && report['events'] is! List ||
            report['effort'] != null && report['effort'] is! int ||
            report['note'] != null && report['note'] is! String) {
          throw const FormatException('Invalid report');
        }
      }
      checked.add((
        entry: _entry(r.sublist(0, 4)),
        report: report == null ? null : jsonEncode(report),
      ));
    }
    return WorkoutArchive._(checked);
  }

  Future<int> restore(Journal j, Set<Lift> selected) async {
    if (selected.isEmpty) return 0;
    final chosen = _rows.where((r) => selected.contains(r.entry.lift)).toList();
    final count = await j.db.transaction((tx) async {
      final current = await _snapshot(j, tx, filter: selected);
      final missing = _missing(chosen, current.map((r) => r.entry));
      for (final item in missing) {
        final e = item.entry;
        await Journal.insert(tx, j.vault, {
          'lift': e.lift.name,
          'stamp': e.time.millisecondsSinceEpoch,
          'seconds': e.seconds,
          'reps': e.reps,
          'metrics': item.report,
        });
      }
      return missing.length;
    });
    await j.reload();
    return count;
  }
}
