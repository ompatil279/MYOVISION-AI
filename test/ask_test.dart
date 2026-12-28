import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/ui/ask.dart';

void main() {
  Map report(String tip, {String variation = 'Standard', int usable = 10}) => {
    'coach': {
      'variation': variation,
      'usable': usable,
      'rows': [
        for (int i = 0; i < 2; i++) {'tip': tip, 'count': 5},
      ],
    },
  };
  test('memory requires independent sets and excludes unusable or different variations', () {
    expect(
      memoryTip([
        report('A'),
        report('A', usable: 0),
        report('A', variation: 'Alternating sides'),
      ]),
      contains('at least two'),
    );
    expect(memoryTip([report('A'), report('B')]), contains('No repeated'));
    expect(
      memoryTip([report('A'), report('B'), report('A')]),
      startsWith('A\nFlagged in 2 of 3'),
    );
  });
}
