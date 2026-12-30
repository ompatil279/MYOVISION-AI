import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/attempts.dart';
import 'package:myovision/vision/trace_reference.dart';

import 'tempo_test.dart' show row;

Map sample(int step) => {
  ...row(step * 4),
  'trace': [
    for (int k = 0; k <= 4; k++) [step * k, 140 - k * 10],
  ],
};
void main() {
  test('reject gaps, wrong side, variation, partials and weak samples', () {
    final a = sample(200), b = sample(275);
    for (final bad in [
      {'full': false},
      {'tracked': false},
      {'quality': .78},
      {'variation': 'other'},
      {'side': 1},
      {'ms': 890},
      {
        'trace': [
          [0, 40],
          [400, 120],
          [800, 90],
        ],
      },
    ]) {
      expect(
        earlierTrace([
          {...a, ...bad},
          b,
        ], 1),
        isNull,
      );
    }
    expect(earlierTrace([a, b], 1), same(a));
    expect(nearestSample(a['trace'], .51), 2);
  });
  testWidgets('compare at the same percentage across different durations', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AngleTrace(sample(275)['trace'], reference: sample(200)),
        ),
      ),
    );
    await t.tap(find.text('Compare with rep 1'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    expect(find.textContaining('120° at 0.55 s'), findsOneWidget);
    expect(find.textContaining('120° at 0.40 s'), findsOneWidget);
    expect(find.textContaining('50%'), findsOneWidget);
  });
}
