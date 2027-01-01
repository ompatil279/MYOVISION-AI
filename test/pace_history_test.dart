import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/pace_history.dart';

import 'tempo_test.dart' show row;

Map<String, dynamic> report(List<int> times) => {
  'eventVersion': 1,
  'events': times.map(row).toList(),
  'view': 'Side',
  'resistance': 10,
};
void main() {
  final time = DateTime(2027);
  test('requires three high quality full reps with a single variation', () {
    final r = report([3000, 3000]);
    for (final bad in [
      {'quality': .2},
      {'full': false},
      {'tracked': false},
      {'variation': 'Paused'},
    ]) {
      expect(
        PaceSet.read(time, {
          ...r,
          'events': [
            ...r['events'],
            {...row(3000), ...bad},
          ],
        }),
        isNull,
      );
    }
    expect(PaceSet.read(time, {}), isNull);
  });
  test(
    'personal target uses the nearest supported preset within tolerance',
    () {
      final p = PaceSet.read(time, report([3000, 3100, 9500]))!;
      expect([p.count, p.within, p.target, p.median], [3, 2, 3, 3100]);
      for (final ms in [0, 1300, 2400, 8000]) {
        expect(PaceSet.read(time, report([ms, ms, ms]))?.target, isNull);
      }
    },
  );
  test('load, view and variation gate deltas', () {
    final r = report([3000, 3000, 3000]);
    final p = PaceSet.read(time, r)!;
    expect(p.mismatch(p), isNull);
    for (final edit in [
      {'resistance': 12},
      {'view': null},
      {'resistance': null},
      {'view': 'Front'},
    ]) {
      expect(p.mismatch(PaceSet.read(time, {...r, ...edit})!), isNotNull);
    }
  });
}
