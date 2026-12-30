import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/context_key.dart';
import 'package:myovision/vision/loading.dart';
import 'package:myovision/vision/motion.dart';

void main() {
  test(
    'matching excludes different views, loads, partials and missing history',
    () {
      final row = {
        'full': true,
        'tracked': true,
        'range': 80,
        'quality': .9,
        'side': 0,
        'variation': 'Standard',
      };
      final data = {
        'eventVersion': 1,
        'view': 'Side',
        'resistance': 10,
        'coach': {'variation': 'Standard'},
        'loading': {'setup': Setup.pair.label},
        'events': [row],
      };
      final key = matchKey(Lift.row, data);
      expect(key, isNotNull);
      expect(matchKey(Lift.row, {}), isNull);
      for (final patch in [
        {'view': 'Diagonal'},
        {'resistance': 12},
        {'view': null},
        {
          'events': [
            {...row, 'full': false},
          ],
        },
        {
          'events': [
            {...row, 'quality': .6},
          ],
        },
      ]) {
        expect(matchKey(Lift.row, {...data, ...patch}), isNot(key));
      }
    },
  );
}
