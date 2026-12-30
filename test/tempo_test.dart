import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/vision/tempo.dart';
import 'package:myovision/ui/attempts.dart';
import 'package:material_ui/material_ui.dart';

Map row(int ms) => {
  'full': true,
  'rep': 1,
  'tracked': true,
  'quality': .9,
  'ms': ms,
  'min': 40,
  'max': 120,
  'range': 80,
  'side': 0,
  'variation': 'Standard',
  'cues': [],
};
void main() {
  test('both edges included, gaps and partials excluded', () {
    expect(paceFor(row(2550), 3), Pace.matched);
    expect(paceFor(row(3450), 3), Pace.matched);
    expect(paceFor(row(3451), 3), Pace.slower);
    expect(paceFor(row(2549), 3), Pace.faster);
    expect(paceFor(row(2549), 0), isNull);
    for (final change in [
      {'quality': .79},
      {'quality': double.nan},
      {'full': false},
      {'ms': -1},
      {'tracked': false},
    ]) {
      expect(paceFor({...row(3000), ...change}, 3), isNull);
    }
    expect(
      paceSummary([
        row(3100),
        row(4000),
        {...row(3000), 'full': false},
      ], 3),
      contains('1/2'),
    );
  });
  testWidgets('target appears in new reports only', (t) async {
    Future<void> show(int? target) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Attempts({
              'eventVersion': 1,
              'events': [row(3000)],
              'tempoSeconds': ?target,
            }),
          ),
        ),
      ),
    );
    await show(null);
    expect(find.textContaining('On pace'), findsNothing);
    await show(3);
    expect(find.textContaining('On pace'), findsOneWidget);
    expect(find.textContaining('1/1 tracked'), findsOneWidget);
  });
}
